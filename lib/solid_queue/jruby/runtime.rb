# frozen_string_literal: true

module SolidQueue
  module JRuby
    class Runtime
      class << self
        # Detect if we're running on JRuby
        def jruby?
          RUBY_ENGINE == 'jruby'
        end

        # Check if we can actually patch Solid Queue
        def compatible?
          jruby? && defined?(::SolidQueue)
        end

        # Determine the best executor for the current runtime
        def best_executor
          return :thread if jruby?
          return :fork if fork_available?
          :spawn # Windows fallback
        end

        # Check if fork is available on this platform
        def fork_available?
          !windows? && Process.respond_to?(:fork)
        end

        # Detect Windows platform
        def windows?
          RUBY_PLATFORM =~ /mswin|mingw|cygwin|windows/i
        end

        # Get comprehensive runtime information
        def info
          {
            ruby_engine: RUBY_ENGINE,
            ruby_version: RUBY_VERSION,
            ruby_platform: RUBY_PLATFORM,
            jruby_version: jruby? ? ::JRUBY_VERSION : nil,
            executor: best_executor,
            compatible: compatible?,
            solid_queue_version: defined?(::SolidQueue::VERSION) ? ::SolidQueue::VERSION : nil
          }
        end
      end
    end
  end
end
