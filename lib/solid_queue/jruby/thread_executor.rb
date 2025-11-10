# frozen_string_literal: true

module SolidQueue
  module JRuby
    # Thread-based executor for JRuby workers
    # Replaces fork-based spawning with thread-based spawning
    # Provides true parallelism on JRuby (no GVL)
    class ThreadExecutor
      attr_reader :threads

      def initialize
        @threads = {}
        @mutex = Mutex.new
        @shutdown = false
        @cleanup_thread = nil
        setup_signal_handlers
        start_cleanup_thread
      end

      # Spawn a new worker thread
      # @param worker_id [String] Unique identifier for this worker
      # @yield Block to execute in the worker thread
      # @return [Thread] The spawned thread
      def spawn(worker_id, &block)
        raise "Cannot spawn workers during shutdown" if @shutdown

        thread = Thread.new do
          setup_thread_state(worker_id)

          begin
            Thread.current[:status] = 'running'
            block.call
          rescue Exception => e
            handle_error(e)
            # Re-raise to let Ruby handle it, but we've logged it
            raise
          ensure
            Thread.current[:status] = 'stopped'
            cleanup_thread_state(worker_id)
          end
        end

        # Set thread to report exceptions
        thread.abort_on_exception = false
        thread.report_on_exception = true

        register_thread(worker_id, thread)
        thread
      end

      # Terminate a worker thread gracefully
      # @param worker_id [String] Worker to terminate
      def terminate(worker_id)
        thread = get_thread(worker_id)
        return unless thread&.alive?

        # Signal shutdown
        thread[:shutdown_requested] = true
        
        # Give it time to finish gracefully (30 second timeout)
        thread.join(30)
        
        # Force kill if still alive
        thread.kill if thread.alive?
        
        unregister_thread(worker_id)
      end

      # Wait for a worker thread to complete
      # @param worker_id [String] Worker to wait for
      def wait(worker_id)
        thread = get_thread(worker_id)
        thread&.join
      end

      # Check if worker thread is alive
      # @param worker_id [String] Worker to check
      # @return [Boolean]
      def alive?(worker_id)
        thread = get_thread(worker_id)
        thread&.alive? || false
      end

      # Get stats for a worker thread
      # @param worker_id [String] Worker to get stats for
      # @return [Hash, nil] Worker statistics or nil if not found
      def stats(worker_id)
        thread = get_thread(worker_id)
        return nil unless thread

        build_stats(thread)
      end

      # Get all worker stats
      # @return [Array<Hash>] Array of worker statistics
      def all_stats
        @mutex.synchronize do
          @threads.map { |id, thread| build_stats(thread) }.compact
        end
      end

      # Shutdown all workers gracefully
      def shutdown_all
        return if @shutdown

        @shutdown = true

        # Stop cleanup thread first
        @cleanup_thread&.kill
        @cleanup_thread = nil

        worker_ids = @mutex.synchronize { @threads.keys }

        # Terminate all workers
        worker_ids.each { |id| terminate(id) }

        # Final cleanup - kill any remaining threads
        remaining = @mutex.synchronize { @threads.values }
        remaining.each do |thread|
          thread.kill if thread.alive?
        rescue => e
          warn "[solid-queue-jruby] Error killing thread: #{e.message}"
        end

        # Clear thread registry
        @mutex.synchronize { @threads.clear }
      end

      private

      # Set up thread-local state for a new worker
      def setup_thread_state(worker_id)
        Thread.current[:worker_id] = worker_id
        Thread.current[:status] = 'starting'
        Thread.current[:jobs_processed] = 0
        Thread.current[:started_at] = Time.now
        Thread.current[:errors] = []
        Thread.current[:shutdown_requested] = false
      end

      # Handle and record errors in worker threads
      def handle_error(error)
        Thread.current[:status] = 'error'
        Thread.current[:errors] ||= []
        Thread.current[:errors] << {
          error: error.class.name,
          message: error.message,
          backtrace: error.backtrace&.first(5),
          timestamp: Time.now
        }

        # Log to STDERR for visibility
        warn "[solid-queue-jruby] Worker #{Thread.current[:worker_id]} error: #{error.class}: #{error.message}"
      rescue => e
        # Don't let error handling itself fail
        warn "[solid-queue-jruby] Error in error handler: #{e.message}"
      end

      # Cleanup when thread exits
      def cleanup_thread_state(worker_id)
        # Clear thread-local variables to prevent memory leaks
        Thread.current[:worker_id] = nil
        Thread.current[:status] = nil
        Thread.current[:jobs_processed] = nil
        Thread.current[:started_at] = nil
        Thread.current[:errors] = nil
        Thread.current[:shutdown_requested] = nil
      rescue => e
        warn "[solid-queue-jruby] Error during thread cleanup: #{e.message}"
      end

      # Setup signal handlers for graceful shutdown
      def setup_signal_handlers
        return unless Runtime.jruby?

        # Handle SIGTERM and SIGINT gracefully
        %w[TERM INT].each do |signal|
          Signal.trap(signal) do
            warn "[solid-queue-jruby] Received SIG#{signal}, shutting down workers..."
            shutdown_all
            exit(0)
          end
        rescue ArgumentError
          # Signal already trapped, skip
        end
      rescue => e
        warn "[solid-queue-jruby] Could not setup signal handlers: #{e.message}"
      end

      # Start background thread to clean up dead threads
      def start_cleanup_thread
        @cleanup_thread = Thread.new do
          loop do
            sleep 60 # Run cleanup every 60 seconds

            break if @shutdown

            begin
              cleanup_dead_threads
            rescue => e
              warn "[solid-queue-jruby] Error in cleanup thread: #{e.message}"
            end
          end
        end

        @cleanup_thread.abort_on_exception = false
        @cleanup_thread.report_on_exception = false
      rescue => e
        warn "[solid-queue-jruby] Could not start cleanup thread: #{e.message}"
      end

      # Remove dead threads from registry
      def cleanup_dead_threads
        dead_workers = []

        @mutex.synchronize do
          @threads.each do |worker_id, thread|
            dead_workers << worker_id unless thread.alive?
          end

          dead_workers.each do |worker_id|
            @threads.delete(worker_id)
          end
        end

        if dead_workers.any?
          warn "[solid-queue-jruby] Cleaned up #{dead_workers.size} dead worker threads"
        end
      end

      # Thread-safe registration
      def register_thread(worker_id, thread)
        @mutex.synchronize { @threads[worker_id] = thread }
      end

      # Thread-safe unregistration
      def unregister_thread(worker_id)
        @mutex.synchronize { @threads.delete(worker_id) }
      end

      # Thread-safe getter
      def get_thread(worker_id)
        @mutex.synchronize { @threads[worker_id] }
      end

      # Build stats hash from thread (without locking)
      def build_stats(thread)
        return nil unless thread

        {
          worker_id: thread[:worker_id],
          status: thread[:status],
          jobs_processed: thread[:jobs_processed] || 0,
          uptime_seconds: thread[:started_at] ? (Time.now - thread[:started_at]).to_i : 0,
          errors_count: thread[:errors]&.size || 0,
          alive: thread.alive?
        }
      end
    end

    # Custom exception for signaling shutdown
    class ShutdownSignal < StandardError; end
  end
end
