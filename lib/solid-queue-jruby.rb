# frozen_string_literal: true

require 'solid_queue'
require 'solid_queue/jruby/version'
require 'solid_queue/jruby/runtime'
require 'solid_queue/jruby/thread_executor'
require 'solid_queue/jruby/supervisor_patch'

module SolidQueue
  module JRuby
    class << self
      # Install JRuby patches for Solid Queue
      # This is called automatically on require if running on JRuby
      # @return [Boolean] true if patches were installed, false otherwise
      def install!
        unless Runtime.jruby?
          warn "[solid-queue-jruby] Not running on JRuby (detected: #{RUBY_ENGINE}). This gem is not needed."
          return false
        end

        unless Runtime.compatible?
          raise "SolidQueue must be loaded before solid-queue-jruby"
        end

        # Apply patches to Solid Queue
        apply_patches!

        puts "[solid-queue-jruby] ✓ JRuby support enabled (v#{VERSION})"
        puts "[solid-queue-jruby] ✓ Using thread-based execution for true parallelism"
        true
      end

      # Get runtime information
      # @return [Hash] Runtime and compatibility information
      def info
        Runtime.info
      end

      private

      # Apply monkey patches to Solid Queue classes
      def apply_patches!
        # Patch Supervisor to use ThreadExecutor
        if defined?(::SolidQueue::Supervisor)
          ::SolidQueue::Supervisor.include(SupervisorPatch)
        end

        # Future: Add worker patches if needed
        # if defined?(::SolidQueue::Worker)
        #   ::SolidQueue::Worker.include(WorkerPatch)
        # end
      end
    end
  end
end

# Auto-install on require (only on JRuby)
SolidQueue::JRuby.install! if SolidQueue::JRuby::Runtime.jruby?
