# frozen_string_literal: true

module SolidQueue
  module JRuby
    # System information for benchmarking and diagnostics
    class SystemInfo
      class << self
        # Get comprehensive system information
        def all
          {
            cpu: cpu_info,
            memory: memory_info,
            ruby: ruby_info,
            jruby: jruby_info,
            os: os_info
          }
        end

        # Display formatted system information
        def display
          info = all

          puts "System Information:"
          puts "  CPU Model: #{info[:cpu][:model]}"
          puts "  CPU Cores: #{info[:cpu][:cores]} (#{info[:cpu][:threads]} threads)"
          puts "  Memory: #{info[:memory][:total_gb]} GB"
          puts "  OS: #{info[:os][:name]} #{info[:os][:version]}"
          puts "  Kernel: #{info[:os][:kernel]}"

          puts "\nRuby Environment:"
          puts "  Engine: #{info[:ruby][:engine]}"
          puts "  Version: #{info[:ruby][:version]}"
          puts "  Platform: #{info[:ruby][:platform]}"

          if info[:jruby][:available]
            puts "\nJRuby Environment:"
            puts "  JRuby Version: #{info[:jruby][:version]}"
            puts "  Java Version: #{info[:jruby][:java_version]}"
            puts "  JVM: #{info[:jruby][:jvm_name]}"
            puts "  Max Memory: #{info[:jruby][:max_memory_mb]} MB"
          end
        end

        private

        def cpu_info
          cores = 0
          threads = 0
          model = 'Unknown'

          if File.exist?('/proc/cpuinfo')
            cpuinfo = File.read('/proc/cpuinfo')

            # Get CPU model
            if cpuinfo =~ /model name\s*:\s*(.+)/
              model = $1.strip
            end

            # Count physical cores and threads
            cores = cpuinfo.scan(/^cpu cores\s*:\s*(\d+)/).flatten.first.to_i
            threads = cpuinfo.scan(/^siblings\s*:\s*(\d+)/).flatten.first.to_i

            # If we can't find cores/threads, count processors
            if cores == 0
              threads = cpuinfo.scan(/^processor\s*:/).size
              cores = threads
            end
          elsif RUBY_PLATFORM =~ /darwin/
            # macOS
            model = `sysctl -n machdep.cpu.brand_string`.strip rescue 'Unknown'
            cores = `sysctl -n hw.physicalcpu`.strip.to_i rescue 0
            threads = `sysctl -n hw.logicalcpu`.strip.to_i rescue 0
          else
            # Fallback
            threads = java.lang.Runtime.getRuntime.availableProcessors rescue 1
            cores = threads
          end

          {
            model: model,
            cores: cores > 0 ? cores : threads,
            threads: threads > 0 ? threads : cores
          }
        rescue => e
          { model: 'Unknown', cores: 1, threads: 1, error: e.message }
        end

        def memory_info
          total_kb = 0
          total_gb = 0

          if File.exist?('/proc/meminfo')
            meminfo = File.read('/proc/meminfo')
            if meminfo =~ /MemTotal:\s+(\d+)\s+kB/
              total_kb = $1.to_i
              total_gb = (total_kb / 1024.0 / 1024.0).round(2)
            end
          elsif RUBY_PLATFORM =~ /darwin/
            # macOS
            mem_bytes = `sysctl -n hw.memsize`.strip.to_i rescue 0
            total_gb = (mem_bytes / 1024.0 / 1024.0 / 1024.0).round(2)
            total_kb = (mem_bytes / 1024.0).to_i
          end

          {
            total_kb: total_kb,
            total_gb: total_gb > 0 ? total_gb : 'Unknown'
          }
        rescue => e
          { total_kb: 0, total_gb: 'Unknown', error: e.message }
        end

        def ruby_info
          {
            engine: RUBY_ENGINE,
            version: RUBY_VERSION,
            platform: RUBY_PLATFORM,
            patchlevel: RUBY_PATCHLEVEL
          }
        end

        def jruby_info
          if RUBY_ENGINE == 'jruby'
            require 'java'

            runtime = java.lang.Runtime.getRuntime
            max_memory_mb = (runtime.maxMemory / 1024.0 / 1024.0).round(0)

            {
              available: true,
              version: JRUBY_VERSION,
              java_version: java.lang.System.getProperty('java.version'),
              jvm_name: java.lang.System.getProperty('java.vm.name'),
              jvm_vendor: java.lang.System.getProperty('java.vm.vendor'),
              max_memory_mb: max_memory_mb
            }
          else
            { available: false }
          end
        rescue => e
          { available: false, error: e.message }
        end

        def os_info
          name = 'Unknown'
          version = ''
          kernel = ''

          if File.exist?('/etc/os-release')
            os_release = File.read('/etc/os-release')
            if os_release =~ /PRETTY_NAME="(.+)"/
              name = $1
            elsif os_release =~ /NAME="(.+)"/
              name = $1
            end
          elsif RUBY_PLATFORM =~ /darwin/
            name = 'macOS'
            version = `sw_vers -productVersion`.strip rescue ''
          elsif RUBY_PLATFORM =~ /mswin|mingw|windows/
            name = 'Windows'
          end

          kernel = `uname -r`.strip rescue RUBY_PLATFORM

          {
            name: name,
            version: version,
            kernel: kernel,
            platform: RUBY_PLATFORM
          }
        rescue => e
          { name: 'Unknown', version: '', kernel: RUBY_PLATFORM, error: e.message }
        end
      end
    end
  end
end
