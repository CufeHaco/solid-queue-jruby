# frozen_string_literal: true

require_relative "lib/solid_queue/jruby/version"

Gem::Specification.new do |spec|
  spec.name = "solid-queue-jruby"
  spec.version = SolidQueue::JRuby::VERSION
  spec.authors = ["Troy Mallory"]
  spec.email = ["troy@cufe-haco.com"]

  spec.summary = "JRuby compatibility layer for Solid Queue"
  spec.description = "Replaces fork-based workers with thread-based workers on JRuby, enabling Solid Queue to work seamlessly on the JVM"
  spec.homepage = "https://github.com/CufeHaco/solid-queue-jruby"
  spec.license = "MIT"
  spec.required_ruby_version = ">= 2.7.0"

  spec.metadata["homepage_uri"] = spec.homepage
  spec.metadata["source_code_uri"] = "https://github.com/CufeHaco/solid-queue-jruby"
  spec.metadata["changelog_uri"] = "https://github.com/CufeHaco/solid-queue-jruby/blob/main/CHANGELOG.md"

  # Specify which files should be added to the gem when it is released.
  spec.files = Dir.chdir(__dir__) do
    Dir["{lib,examples}/**/*", "*.md", "LICENSE.txt"].select { |f| File.file?(f) }
  end

  spec.bindir = "exe"
  spec.executables = spec.files.grep(%r{\Aexe/}) { |f| File.basename(f) }
  spec.require_paths = ["lib"]

  # Runtime dependencies
  spec.add_dependency "solid_queue", ">= 0.1.0"

  # Development dependencies
  spec.add_development_dependency "rake", "~> 13.0"
  spec.add_development_dependency "minitest", "~> 5.0"

  # Platform specific
  spec.platform = Gem::Platform::RUBY
end
