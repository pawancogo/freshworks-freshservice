# frozen_string_literal: true

require "optparse"
require "json"
require "open3"
require "fileutils"
require "set"
require "time"

module WithinFileOrderCheck
  module Main
  end
  VERSION = "1.0.0"

  ExampleResult = Struct.new(
    :id,              # "[1:3:2]"
    :description,     # "validates presence of subject"
    :defined_status,  # :passed/:failed
    :random_statuses, # [{seed: 12345, status: :failed}, ...]
    :classification,  # :order_dependent/:broken/:intermittent/:clean
    keyword_init: true
  )

  Result = Struct.new(
    :file,
    :defined_status,
    :random_results,
    :classification,
    :examples,        # Array<ExampleResult>
    keyword_init: true
  )

  SPEC_FILE_REGEX = %r{
    ^(?:
      spec/.*_spec\.rb |
      components/[^/]+/spec/.*_spec\.rb |
      components/[^/]+/integration_spec/.*_spec\.rb |
      unit/.*_spec\.rb |
      components/[^/]+/unit/.*_spec\.rb |
      spec/api/unit/.*_spec\.rb
    )$
  }x

  SpecFilter = Module.new do
    extend self

    def normalize(path)
      return "" unless path
      path.to_s.sub(%r{^\./+}, "")
    end

    def spec_file?(path)
      normalize(path).match?(SPEC_FILE_REGEX)
    end

    def filter(paths)
      paths
        .map { |p| normalize(p) }
        .select { |p| spec_file?(p) }
        .uniq
    end

    def integration_spec?(path)
      p = normalize(path)
      p.start_with?("spec/integration/") || p =~ %r{^components/[^/]+/integration_spec/}
    end

    def unit_spec?(path)
      p = normalize(path)
      p.start_with?("unit/") ||
        p =~ %r{^components/[^/]+/unit/} ||
        p.start_with?("spec/api/unit/")
    end

    def spec_type_tag(path)
      if integration_spec?(path)
        "--tag type:request"
      elsif unit_spec?(path)
        "--tag type:unit"
      else
        nil
      end
    end
  end

  Runner = Module.new do
    extend self

    def check(file, random_runs:, verbose: false, json_output_dir: nil)
      random_runs = Integer(random_runs)
      raise ArgumentError, "random_runs must be >= 1" if random_runs < 1

      tag = SpecFilter.spec_type_tag(file)

      # Create temp dir for JSON reports if json_output_dir is provided
      temp_json_dir = nil
      if json_output_dir
        temp_json_dir = File.join(json_output_dir, "temp_json_#{File.basename(file, ".rb")}")
        FileUtils.mkdir_p(temp_json_dir)
      end

      defined_status = run_rspec(file, "--order defined", tag: tag, verbose: verbose, json_output_dir: temp_json_dir, run_label: "defined")

      # Always run random runs even if defined order fails
      # Reason: File may have backlogged broken examples + NEW order-dependent examples
      # Backlog filtering (in Jenkins) will handle the broken examples
      # We need to discover order dependencies in non-backlogged examples
      random_results = []
      random_runs.times do
        seed = rand(1..99999)
        status = run_rspec(file, "--order random:#{seed}", tag: tag, verbose: verbose, json_output_dir: temp_json_dir, run_label: "random_#{seed}")
        random_results << { seed: seed, status: status }
      end

      # Parse all JSON reports to build example-level tracking
      examples = []
      examples = build_example_results(temp_json_dir, random_results) if temp_json_dir

      # Classify file based on defined status and random results
      classification = if defined_status == :fail
        :broken  # Failed in defined order = broken spec
      else
        classify(random_results)  # Check random results for order dependencies
      end

      # Clean up temp JSON dir
      FileUtils.rm_rf(temp_json_dir) if temp_json_dir

      Result.new(
        file: file,
        defined_status: ((defined_status == :pass) ? :pass : :fail),
        random_results: random_results,
        classification: classification,
        examples: examples
      )
    end

    def parse_json_examples(json_path, run_type, seed)
      return [] unless File.exist?(json_path)

      begin
        data = JSON.parse(File.read(json_path))
        examples = data.dig("examples") || []
        examples.map do |ex|
          {
            id: ex["id"],
            description: ex["full_description"],
            status: ((ex["status"] == "passed") ? :passed : :failed),
            run_type: run_type,
            seed: seed
          }
        end
      rescue JSON::ParserError, StandardError => e
        $stderr.puts "Warning: Failed to parse JSON #{json_path}: #{e.message}" if $VERBOSE
        []
      end
    end

    def build_example_results(json_dir, random_results)
      # Parse defined order run
      defined_json = File.join(json_dir, "rspec_defined.json")
      defined_examples = parse_json_examples(defined_json, "defined", 0)

      # Build a map of example id → ExampleResult
      example_map = {}
      defined_examples.each do |ex|
        example_map[ex[:id]] = ExampleResult.new(
          id: ex[:id],
          description: ex[:description],
          defined_status: ex[:status],
          random_statuses: [],
          classification: :clean
        )
      end

      # Parse random runs
      random_results.each do |rr|
        seed = rr[:seed]
        json_file = File.join(json_dir, "rspec_random_#{seed}.json")
        random_examples = parse_json_examples(json_file, "random", seed)

        random_examples.each do |ex|
          example_map[ex[:id]].random_statuses << { seed: seed, status: ex[:status] } if example_map[ex[:id]]
        end
      end

      # Classify each example
      example_map.each_value do |ex_result|
        ex_result.classification = classify_example(ex_result)
      end

      example_map.values
    end

    def classify_example(example_result)
      # Broken: Failed in defined order
      return :broken if example_result.defined_status == :failed

      # Check random runs
      failures = example_result.random_statuses.select { |r| r[:status] == :failed }
      return :clean if failures.empty?

      total_random = example_result.random_statuses.size
      # Intermittent: All random runs failed (but defined passed)
      return :intermittent if failures.size == total_random

      # Order dependent: Some random runs failed (but defined passed)
      :order_dependent
    end

    def classify(random_results)
      failures = random_results.select { |r| r[:status] == :fail }
      return :clean if failures.empty?

      # If all random runs failed, it's intermittent/flaky
      # If some failed, it's order_dependent
      ((failures.size == random_results.size) ? :intermittent : :order_dependent)
    end

    def run_rspec(file, order_args, tag: nil, verbose: false, json_output_dir: nil, run_label: nil)
      env = { "DISABLE_SIMPLECOV" => "true" }
      cmd_parts = %w[bin/smart_rspec]
      cmd_parts.concat(tag.split(" ")) if tag
      cmd_parts.concat(order_args.split(" "))
      cmd_parts << file
      cmd_parts.concat(["--format", "progress"])

      # Add JSON output if requested (for CI mode)
      if json_output_dir && run_label
        json_file = File.join(json_output_dir, "rspec_#{run_label}.json")
        cmd_parts.concat(["--format", "json", "--out", json_file])
      end

      if verbose
        $stderr.puts "\n  $ #{cmd_parts.join(" ")}"
        output, status = Open3.capture2e(env, *cmd_parts)
        $stderr.puts output
      else
        _, status = Open3.capture2e(env, *cmd_parts)
      end

      status.success? ? :pass : :fail
    end
  end

  Reporter = Module.new do
    extend self

    def use_color?
      return false if ENV["NO_COLOR"]
      $stdout.tty?
    end

    def colorize(text, code)
      return text unless use_color?
      "\e[#{code}m#{text}\e[0m"
    end

    def green(text)  = colorize(text, 32)
    def red(text)    = colorize(text, 31)
    def yellow(text) = colorize(text, 33)
    def blue(text)   = colorize(text, 34)
    def bold(text)   = colorize(text, 1)

    def print_results(results, random_runs:)
      file_count = results.size
      $stdout.puts bold("Within-File Order Check - #{file_count} file#{"s" if file_count != 1}, #{random_runs} random run#{"s" if random_runs != 1} each")
      $stdout.puts bold("=" * 60)
      $stdout.puts

      results.each { |result| print_result(result) }
      print_summary(results)
    end

    def print_result(result)
      case result.classification
      when :clean then print_clean(result)
      when :order_dependent then print_order_dependent(result)
      when :broken then print_broken(result)
      when :intermittent then print_intermittent(result)
      end
      $stdout.puts
    end

    def print_clean(result)
      total_runs = 1 + result.random_results.size
      $stdout.puts "#{green("✓")} #{result.file} - #{green("all passed")} (#{total_runs} runs)"
    end

    def print_order_dependent(result)
      $stdout.puts "#{red("✗")} #{result.file} - #{red("ORDER DEPENDENCY DETECTED")}"
      $stdout.puts "  Defined:        #{green("PASS")}"
      print_random_runs(result)
      first_fail = result.random_results.find { |rr| rr[:status] == :fail }
      return unless first_fail

      tag = SpecFilter.spec_type_tag(result.file)
      tag_str = tag ? "#{tag} " : ""
      $stdout.puts "  #{blue("Reproduce")}: bin/smart_rspec #{tag_str}#{result.file} --order random:#{first_fail[:seed]}"
      $stdout.puts "  #{blue("Tip")}: Add --bisect=verbose to find minimal example pair"
    end

    def print_broken(result)
      $stdout.puts "#{red("✗")} #{result.file} - #{yellow("BROKEN")} (fails in defined order too)"
      $stdout.puts "  Defined:        #{red("FAIL")}"
      print_random_runs(result)
      tag = SpecFilter.spec_type_tag(result.file)
      tag_str = tag ? "#{tag} " : ""
      $stdout.puts "  #{blue("Reproduce")}: bin/smart_rspec #{tag_str}#{result.file} --order defined"
    end

    def print_intermittent(result)
      $stdout.puts "#{red("✗")} #{result.file} - #{yellow("INTERMITTENT")} (passed defined, failed all random)"
      $stdout.puts "  Defined:        #{green("PASS")}"
      print_random_runs(result)
      first_fail = result.random_results.first
      return unless first_fail

      tag = SpecFilter.spec_type_tag(result.file)
      tag_str = tag ? "#{tag} " : ""
      $stdout.puts "  #{blue("Reproduce")}: bin/smart_rspec #{tag_str}#{result.file} --order random:#{first_fail[:seed]}"
      $stdout.puts "  #{blue("Note")}: Likely timing or environment issue (not order-dependent)"
    end

    def print_random_runs(result)
      result.random_results.each do |rr|
        status_str = (rr[:status] == :pass) ? green("PASS") : red("FAIL")
        $stdout.puts "  Random (#{rr[:seed].to_s.ljust(5)}): #{status_str}"
      end
    end

    def print_summary(results)
      clean = results.count { |r| r.classification == :clean }
      order_dep = results.count { |r| r.classification == :order_dependent }
      broken = results.count { |r| r.classification == :broken }
      intermittent = results.count { |r| r.classification == :intermittent }

      parts = []
      parts << green("#{clean} passed") if clean > 0
      parts << red("#{order_dep} order-dependent") if order_dep > 0
      parts << yellow("#{broken} broken") if broken > 0
      parts << yellow("#{intermittent} intermittent") if intermittent > 0

      $stdout.puts bold("Summary: #{parts.join(", ")}")
    end

    def to_json(results, random_runs:)
      output = {
        timestamp: Time.now.iso8601,
        files_checked: results.size,
        random_runs: random_runs,
        results: {},
        summary: {
          clean: results.count { |r| r.classification == :clean },
          order_dependent: results.count { |r| r.classification == :order_dependent },
          broken: results.count { |r| r.classification == :broken },
          intermittent: results.count { |r| r.classification == :intermittent }
        }
      }

      results.each { |result| output[:results][result.file] = build_json_entry(result) }
      JSON.pretty_generate(output)
    end

    def build_json_entry(result)
      entry = {
        status: result.classification.to_s,
        defined: result.defined_status.to_s,
        random: result.random_results.map { |rr| { seed: rr[:seed], status: rr[:status].to_s } }
      }

      if [:order_dependent, :intermittent].include?(result.classification)
        first_fail = result.random_results.find { |rr| rr[:status] == :fail }
        if first_fail
          tag = SpecFilter.spec_type_tag(result.file)
          tag_str = tag ? "#{tag} " : ""
          entry[:reproduce] = "bin/smart_rspec #{tag_str}#{result.file} --order random:#{first_fail[:seed]}"
          entry[:bisect] = "Add --bisect=verbose to find minimal example pair"
        end
      end
      entry
    end
  end

  GitDiff = Module.new do
    extend self

    def detect_base_branch
      %w[prestaging main].find do |branch|
        system("git rev-parse --verify origin/#{branch} >/dev/null 2>&1")
      end || "main"
    end

    def changed_files(base_branch)
      output, status = Open3.capture2e(
        "git",
        "diff",
        "--name-only",
        "--diff-filter=ACMR",
        "origin/#{base_branch}...HEAD"
      )
      unless status.success?
        $stderr.puts "Error: git diff failed. Are you in a git repository?"
        abort
      end
      output.split("\n")
    end
  end

  CLI = Class.new do
    def initialize(args)
      @args = args
      @random_runs = 3
      @git_diff = false
      @git_diff_branch = nil
      @json_output = false
      @verbose = false
      @verbose_explicitly_set = false  # Track if user explicitly set verbose
      @ci_mode = false
      @output_dir = "tmp"
      @files = []
    end

    def run
      parse_options
      setup_verbose_mode
      preflight_checks
      resolve_files

      abort_if_no_files

      $stdout.puts "Running order check on #{@files.size} file#{"s" if @files.size != 1}..." unless @ci_mode || @json_output

      results = run_checks
      output_results(results)

      has_failures = results.any? { |r| r.classification != :clean }
      abort if has_failures
    end

    def setup_verbose_mode
      return if @ci_mode || @json_output || @verbose_explicitly_set

      @verbose = true
      $stderr.puts "ℹ️  Verbose mode enabled (RSpec output will be shown). Use --quiet to disable."
      $stderr.puts
    end

    def run_checks
      @files.map do |file|
        json_dir = @ci_mode ? @output_dir : nil
        Runner.check(file, random_runs: @random_runs, verbose: @verbose, json_output_dir: json_dir)
      end
    end

    def output_results(results)
      if @ci_mode
        require_relative "ci_reporter_module"
        CIReporter.write_artifacts(results, output_dir: @output_dir, random_runs: @random_runs)
      elsif @json_output
        json_path = File.join(@output_dir, "order_check_results.json")
        FileUtils.mkdir_p(@output_dir)
        File.write(json_path, Reporter.to_json(results, random_runs: @random_runs))
        $stdout.puts "JSON output written to #{json_path}"
      else
        Reporter.print_results(results, random_runs: @random_runs)
      end
    end

    def abort_if_no_files
      return unless @files.empty?

      $stderr.puts "No spec files to check"
      abort
    end

    private

    def parse_options
      OptionParser.new do |opts|
        opts.banner = "Usage: within-file-check [options] [files...]"

        opts.on("-r", "--random-runs N", Integer, "Number of random seed runs per file (default: 3)") do |n|
          @random_runs = n
        end

        opts.on("-g", "--git-diff [BRANCH]", "Check files changed vs BRANCH (default: auto-detect prestaging/main)") do |branch|
          @git_diff = true
          @git_diff_branch = branch
        end

        opts.on("-j", "--json", "Output results as JSON to tmp/order_check_results.json") do
          @json_output = true
        end

        opts.on("-v", "--verbose", "Show RSpec output (default for local runs)") do
          @verbose = true
          @verbose_explicitly_set = true
        end

        opts.on("-q", "--quiet", "Suppress RSpec output (show only final results)") do
          @verbose = false
          @verbose_explicitly_set = true
        end

        opts.on("--ci-mode", "Enable CI-specific output format") do
          @ci_mode = true
        end

        opts.on("-o", "--output-dir DIR", "Output directory for reports (default: tmp)") do |dir|
          @output_dir = dir
        end

        opts.on("--no-color", "Disable colored output") do
          ENV["NO_COLOR"] = "1"
        end

        opts.on("-h", "--help", "Show this help message") do
          $stdout.puts opts
          return
        end

        opts.on("--version", "Show version") do
          $stdout.puts "within-file-check #{VERSION}"
          return
        end
      end.parse!(@args)

      @files = @args
    end

    def preflight_checks
      unless File.directory?("spec")
        $stderr.puts "Error: spec/ directory not found. Are you in the itildesk repo root?"
        abort
      end

      unless File.executable?("bin/smart_rspec")
        $stderr.puts "Error: bin/smart_rspec not available or not executable"
        abort
      end

      return unless @git_diff
      return if File.directory?(".git")

      $stderr.puts "Error: Not a git repository"
      abort

    end

    def resolve_files
      if @git_diff
        resolve_git_diff_files
      else
        resolve_manual_files
      end
    end

    def resolve_git_diff_files
      base_branch = @git_diff_branch || GitDiff.detect_base_branch
      changed_files = GitDiff.changed_files(base_branch)
      @files = SpecFilter.filter(changed_files)

      if @files.empty?
        $stderr.puts "No spec files changed vs origin/#{base_branch}"
        abort
      end

      return if @ci_mode || @json_output
      $stdout.puts "Found #{@files.size} changed spec file#{"s" if @files.size != 1} vs origin/#{base_branch}"
    end

    def resolve_manual_files
      unless @files.any?
        $stderr.puts "Error: No files specified"
        $stderr.puts "Usage: within-file-check [options] [files...]"
        $stderr.puts "       within-file-check --git-diff [branch]"
        abort
      end

      @files.each do |file|
        $stderr.puts "Warning: File not found, skipping: #{file}" unless File.exist?(file)
      end

      @files = SpecFilter.filter(@files).select { |f| File.exist?(f) }

      abort "Error: No valid spec files provided" if @files.empty?
    end
  end
end
