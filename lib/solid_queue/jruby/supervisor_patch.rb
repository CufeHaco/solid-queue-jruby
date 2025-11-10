# frozen_string_literal: true

module SolidQueue
  module JRuby
    # Patch module for Solid Queue's Supervisor class
    # Replaces fork-based worker spawning with thread-based spawning on JRuby
    module SupervisorPatch
      def self.included(base)
        return unless Runtime.jruby?

        base.class_eval do
          attr_reader :thread_executor

          # Store original methods before we override them
          alias_method :original_initialize, :initialize
          alias_method :original_spawn_worker, :spawn_worker
          alias_method :original_terminate_worker, :terminate_worker

          # Override initialize to set up thread executor
          def initialize(*args)
            original_initialize(*args)
            @thread_executor = ThreadExecutor.new if Runtime.jruby?
          end

          # Override spawn_worker to use threads on JRuby
          def spawn_worker
            if Runtime.jruby?
              worker_id = generate_worker_id
              @thread_executor.spawn(worker_id) do
                original_spawn_worker
              end
            else
              original_spawn_worker
            end
          end

          # Override terminate_worker to use thread executor
          def terminate_worker(worker_id)
            if Runtime.jruby? && @thread_executor
              @thread_executor.terminate(worker_id)
            else
              original_terminate_worker(worker_id)
            end
          end

          # Override worker_stats to get thread-based stats
          def worker_stats
            if Runtime.jruby? && @thread_executor
              @thread_executor.all_stats
            else
              super
            end
          end

          private

          # Generate unique worker ID for thread tracking
          def generate_worker_id
            "jruby-worker-#{Process.pid}-#{Thread.current.object_id}-#{Time.now.to_i}"
          end
        end
      end
    end
  end
end
