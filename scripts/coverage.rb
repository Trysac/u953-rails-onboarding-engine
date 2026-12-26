# frozen_string_literal: true

# Starts SimpleCov before RSpec loads the library (`rspec --require ./scripts/coverage.rb`, run by scripts/check.rb).
# Line coverage of lib/ only; every file of lib/ counts, loaded or not. The report goes to FABRICA_COVERAGE_DIR (a
# temporary folder chosen by check.rb), never into the repository. Factory-owned file: agents must not edit it.

require "simplecov"

SimpleCov.root(Dir.pwd)
SimpleCov.coverage_dir(ENV.fetch("FABRICA_COVERAGE_DIR", "coverage"))
SimpleCov.formatter = SimpleCov::Formatter::SimpleFormatter
SimpleCov.print_error_status = false
# The markers that hide code from the threshold are not allowed in lib/.
hidden = Dir.glob("lib/**/*.rb").select { |file| File.read(file).match?(/#\s*(:nocov:|simplecov:disable)/) }
abort "coverage: these files hide code from the threshold: #{hidden.join(", ")}" unless hidden.empty?
SimpleCov.start do
  enable_coverage :line
  cover "lib/**/*.rb"
end
