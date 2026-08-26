# frozen_string_literal: true

require "tmpdir"
require_relative "../../lib/within_file_order_check/main"
require_relative "../../lib/within_file_order_check/ci_reporter_module"

RSpec.describe WithinFileOrderCheck, type: :unit do
  describe 'VERSION' do
    it 'is defined' do
      expect(WithinFileOrderCheck::VERSION).to eq('1.0.0')
    end
  end

  describe WithinFileOrderCheck::SpecFilter do
    describe '.normalize' do
      it 'removes leading ./ from paths' do
        expect(described_class.normalize('./spec/models/ticket_spec.rb')).to eq('spec/models/ticket_spec.rb')
      end

      it 'handles paths without ./' do
        expect(described_class.normalize('spec/models/ticket_spec.rb')).to eq('spec/models/ticket_spec.rb')
      end

      it 'returns empty string for nil' do
        expect(described_class.normalize(nil)).to eq('')
      end
    end

    describe '.spec_file?' do
      it 'identifies valid spec files' do
        expect(described_class.spec_file?('spec/models/ticket_spec.rb')).to be true
        expect(described_class.spec_file?('components/foo/spec/bar_spec.rb')).to be true
        expect(described_class.spec_file?('components/foo/integration_spec/bar_spec.rb')).to be true
        expect(described_class.spec_file?('unit/foo_spec.rb')).to be true
        expect(described_class.spec_file?('components/foo/unit/bar_spec.rb')).to be true
        expect(described_class.spec_file?('spec/api/unit/foo_spec.rb')).to be true
      end

      it 'rejects invalid files' do
        expect(described_class.spec_file?('spec/models/ticket.rb')).to be false
        expect(described_class.spec_file?('app/models/ticket_spec.rb')).to be false
        expect(described_class.spec_file?('README.md')).to be false
      end
    end

    describe '.filter' do
      it 'filters and normalizes spec files' do
        paths = ['./spec/models/ticket_spec.rb', 'app/models/ticket.rb', 'spec/models/user_spec.rb']
        result = described_class.filter(paths)
        expect(result).to contain_exactly('spec/models/ticket_spec.rb', 'spec/models/user_spec.rb')
      end

      it 'removes duplicates' do
        paths = ['spec/models/ticket_spec.rb', './spec/models/ticket_spec.rb']
        result = described_class.filter(paths)
        expect(result).to eq(['spec/models/ticket_spec.rb'])
      end
    end

    describe '.integration_spec?' do
      it 'identifies integration specs' do
        expect(described_class.integration_spec?('spec/integration/foo_spec.rb')).to be_truthy
        expect(described_class.integration_spec?('components/bar/integration_spec/baz_spec.rb')).to be_truthy
        expect(described_class.integration_spec?('spec/models/ticket_spec.rb')).to be_falsey
      end
    end

    describe '.unit_spec?' do
      it 'identifies unit specs' do
        expect(described_class.unit_spec?('unit/foo_spec.rb')).to be_truthy
        expect(described_class.unit_spec?('components/bar/unit/baz_spec.rb')).to be_truthy
        expect(described_class.unit_spec?('spec/api/unit/foo_spec.rb')).to be_truthy
        expect(described_class.unit_spec?('spec/models/ticket_spec.rb')).to be_falsey
      end
    end

    describe '.spec_type_tag' do
      it 'returns correct tag for integration specs' do
        expect(described_class.spec_type_tag('spec/integration/foo_spec.rb')).to eq('--tag type:request')
      end

      it 'returns correct tag for unit specs' do
        expect(described_class.spec_type_tag('unit/foo_spec.rb')).to eq('--tag type:unit')
      end

      it 'returns nil for regular specs' do
        expect(described_class.spec_type_tag('spec/models/ticket_spec.rb')).to be_nil
      end
    end
  end

  describe WithinFileOrderCheck::Reporter do
    describe '.use_color?' do
      around do |example|
        original_no_color = ENV['NO_COLOR']
        example.run
      ensure
        original_no_color.nil? ? ENV.delete('NO_COLOR') : ENV['NO_COLOR'] = original_no_color
      end

      it 'returns false when NO_COLOR is set' do
        ENV['NO_COLOR'] = '1'
        expect(described_class.use_color?).to be false
      end

      it 'checks if stdout is a tty' do
        ENV.delete('NO_COLOR')
        allow($stdout).to receive(:tty?).and_return(true)
        expect(described_class.use_color?).to be true
      end
    end

    describe '.to_json' do
      it 'generates correct JSON structure' do
        results = [
          WithinFileOrderCheck::Result.new(
            file: 'spec/models/ticket_spec.rb',
            defined_status: :pass,
            random_results: [{ seed: 12345, status: :pass }],
            classification: :clean
          )
        ]

        json_output = described_class.to_json(results, random_runs: 1)
        parsed = JSON.parse(json_output)

        expect(parsed['files_checked']).to eq(1)
        expect(parsed['random_runs']).to eq(1)
        expect(parsed['summary']['clean']).to eq(1)
        expect(parsed['results']['spec/models/ticket_spec.rb']['status']).to eq('clean')
      end

      it 'includes reproduce commands for order-dependent specs' do
        results = [
          WithinFileOrderCheck::Result.new(
            file: 'spec/models/ticket_spec.rb',
            defined_status: :pass,
            random_results: [{ seed: 12345, status: :fail }],
            classification: :order_dependent
          )
        ]

        json_output = described_class.to_json(results, random_runs: 1)
        parsed = JSON.parse(json_output)

        expect(parsed['results']['spec/models/ticket_spec.rb']['reproduce']).to include('--order random:12345')
        expect(parsed['results']['spec/models/ticket_spec.rb']['bisect']).to include('--bisect=verbose')
      end
    end
  end

  describe WithinFileOrderCheck::CIReporter do
    describe ".write_artifacts" do
      let(:output_dir) { Dir.mktmpdir("order_check_") }
      let(:random_runs) { 2 }

      after { FileUtils.rm_rf(output_dir) }

      def read_artifact(name)
        path = File.join(output_dir, name)
        File.exist?(path) ? File.read(path) : nil
      end

      def parse_json_artifact(name)
        content = read_artifact(name)
        content ? JSON.parse(content) : nil
      end

      def make_result(file:, classification:, defined_status: :pass, random_results: nil)
        rr = random_results || ((classification == :clean) ? [{ seed: 11111, status: :pass }] : [{ seed: 11111, status: :fail }])
        WithinFileOrderCheck::Result.new(
          file: file,
          defined_status: defined_status,
          random_results: rr,
          classification: classification,
          examples: nil
        )
      end

      it "produces all 7 required artifacts" do
        results = [
          make_result(file: "spec/models/ticket_spec.rb", classification: :order_dependent,
            random_results: [{ seed: 12345, status: :fail }])
        ]
        described_class.write_artifacts(results, output_dir: output_dir, random_runs: random_runs)

        expect(File.exist?(File.join(output_dir, "order_dependency_detected.txt"))).to be true
        expect(File.exist?(File.join(output_dir, "new_failing_specs.txt"))).to be true
        expect(File.exist?(File.join(output_dir, "min_repro_commands.txt"))).to be true
        expect(File.exist?(File.join(output_dir, "min_repro_commands.json"))).to be true
        expect(File.exist?(File.join(output_dir, "order_check_detailed.json"))).to be true
        expect(File.exist?(File.join(output_dir, "order_check_report.html"))).to be true
        expect(File.exist?(File.join(output_dir, "summary_flags.json"))).to be true

        expect(read_artifact("order_dependency_detected.txt")).to eq("true\n")
        expect(read_artifact("new_failing_specs.txt")).to eq("spec/models/ticket_spec.rb\n")
        expect(parse_json_artifact("summary_flags.json")["order_dependency_detected"]).to be true
        html = read_artifact("order_check_report.html")
        expect(html).to include("<body>")
        expect(html).to include("</body>")
        expect(html).to include("spec/models/ticket_spec.rb")
      end

      it "produces empty new_failing_specs when all pass" do
        results = [
          make_result(file: "spec/models/ticket_spec.rb", classification: :clean)
        ]
        described_class.write_artifacts(results, output_dir: output_dir, random_runs: random_runs)

        expect(read_artifact("order_dependency_detected.txt")).to eq("false\n")
        expect(read_artifact("new_failing_specs.txt")).to eq("")
        expect(parse_json_artifact("summary_flags.json")["order_dependency_detected"]).to be false
        html = read_artifact("order_check_report.html")
        expect(html).to include("All files passed in all orderings")
      end
    end

    describe '.write_artifacts_with_backlog' do
      let(:output_dir) { Dir.mktmpdir("order_check_") }
      let(:random_runs) { 2 }

      after { FileUtils.rm_rf(output_dir) }

      def read_artifact(name)
        path = File.join(output_dir, name)
        File.exist?(path) ? File.read(path) : nil
      end

      def parse_json_artifact(name)
        content = read_artifact(name)
        content ? JSON.parse(content) : nil
      end

      def make_result(file:, classification:, defined_status: :pass, random_results: nil, examples: nil)
        rr = random_results || ((classification == :clean) ? [{ seed: 11111, status: :pass }] : [{ seed: 11111, status: :fail }])
        WithinFileOrderCheck::Result.new(
          file: file,
          defined_status: defined_status,
          random_results: rr,
          classification: classification,
          examples: examples
        )
      end

      def make_example(id:, description:, classification:, defined_status: :passed, random_statuses: nil)
        rs = random_statuses || [{ seed: 11111, status: :failed }]
        WithinFileOrderCheck::ExampleResult.new(
          id: id,
          description: description,
          defined_status: defined_status,
          random_statuses: rs,
          classification: classification
        )
      end

      it '1. All files pass' do
        results = [
          make_result(file: "spec/models/ticket_spec.rb", classification: :clean),
          make_result(file: "spec/models/user_spec.rb", classification: :clean)
        ]
        described_class.write_artifacts_with_backlog(results, output_dir: output_dir, random_runs: random_runs)

        expect(read_artifact("order_dependency_detected.txt")).to eq("false\n")
        expect(read_artifact("new_failing_specs.txt")).to eq("")
        expect(read_artifact("min_repro_commands.txt")).not_to include("### spec/models/ticket_spec.rb")
        expect(parse_json_artifact("order_check_detailed.json")["files"]).to be_empty
        expect(parse_json_artifact("summary_flags.json")["order_dependency_detected"]).to be false
        expect(parse_json_artifact("summary_flags.json")["order_check_failed"]).to be false
        html = read_artifact("order_check_report.html")
        expect(html).to include("<body>")
        expect(html).to include("</body>")
        expect(html).to include("All files passed in all orderings")
      end

      it '2. One file order dependent (New)' do
        results = [
          make_result(file: "spec/models/ticket_spec.rb", classification: :order_dependent,
            random_results: [{ seed: 12345, status: :fail }, { seed: 67890, status: :pass }])
        ]
        described_class.write_artifacts_with_backlog(results, output_dir: output_dir, random_runs: random_runs)

        expect(read_artifact("order_dependency_detected.txt")).to eq("true\n")
        expect(read_artifact("new_failing_specs.txt")).to eq("spec/models/ticket_spec.rb\n")
        expect(read_artifact("min_repro_commands.txt")).to include("--order random:12345")
        detailed = parse_json_artifact("order_check_detailed.json")
        expect(detailed["files"]["spec/models/ticket_spec.rb"]["blocks_pr"]).to be true
        expect(parse_json_artifact("summary_flags.json")["order_dependency_detected"]).to be true
        html = read_artifact("order_check_report.html")
        expect(html).to include("spec/models/ticket_spec.rb")
        expect(html).to include("ORDER DEPENDENCY")
      end

      it '3. One file broken (New)' do
        results = [
          make_result(file: "spec/models/user_spec.rb", classification: :broken, defined_status: :fail)
        ]
        described_class.write_artifacts_with_backlog(results, output_dir: output_dir, random_runs: random_runs)

        expect(read_artifact("order_dependency_detected.txt")).to eq("true\n")
        expect(read_artifact("new_failing_specs.txt")).to eq("spec/models/user_spec.rb\n")
        expect(read_artifact("min_repro_commands.txt")).to include("--order defined")
        detailed = parse_json_artifact("order_check_detailed.json")
        expect(detailed["files"]["spec/models/user_spec.rb"]["blocks_pr"]).to be true
        html = read_artifact("order_check_report.html")
        expect(html).to include("spec/models/user_spec.rb")
        expect(html).to include("BROKEN")
      end

      it '4. One file intermittent (New)' do
        results = [
          make_result(file: "spec/models/comment_spec.rb", classification: :intermittent,
            random_results: [{ seed: 11111, status: :fail }, { seed: 22222, status: :fail }])
        ]
        described_class.write_artifacts_with_backlog(results, output_dir: output_dir, random_runs: random_runs)

        expect(read_artifact("order_dependency_detected.txt")).to eq("true\n")
        expect(read_artifact("new_failing_specs.txt")).to eq("spec/models/comment_spec.rb\n")
        detailed = parse_json_artifact("order_check_detailed.json")
        expect(detailed["files"]["spec/models/comment_spec.rb"]["classification"]).to eq("intermittent")
        expect(detailed["files"]["spec/models/comment_spec.rb"]["blocks_pr"]).to be true
        html = read_artifact("order_check_report.html")
        expect(html).to include("INTERMITTENT")
      end

      it '5. Mixed files (clean + order_dependent + broken)' do
        results = [
          make_result(file: "spec/models/clean_spec.rb", classification: :clean),
          make_result(file: "spec/models/order_dep_spec.rb", classification: :order_dependent,
            random_results: [{ seed: 11111, status: :fail }]),
          make_result(file: "spec/models/broken_spec.rb", classification: :broken, defined_status: :fail)
        ]
        described_class.write_artifacts_with_backlog(results, output_dir: output_dir, random_runs: random_runs)

        expect(read_artifact("order_dependency_detected.txt")).to eq("true\n")
        new_failing = read_artifact("new_failing_specs.txt")
        expect(new_failing).to include("order_dep_spec.rb")
        expect(new_failing).to include("broken_spec.rb")
        min_repro = read_artifact("min_repro_commands.txt")
        expect(min_repro).to include("order_dep_spec.rb")
        expect(min_repro).to include("broken_spec.rb")
        detailed = parse_json_artifact("order_check_detailed.json")
        expect(detailed["summary"]["clean_count"]).to eq(1)
        expect(detailed["summary"]["order_dependent_count"]).to eq(1)
        expect(detailed["summary"]["broken_count"]).to eq(1)
        html = read_artifact("order_check_report.html")
        expect(html).to include("order_dep_spec.rb")
        expect(html).to include("broken_spec.rb")
      end

      it '6. All failures in backlog (Does not block PR)' do
        results = [
          make_result(file: "spec/models/ticket_spec.rb", classification: :order_dependent,
            random_results: [{ seed: 12345, status: :fail }],
            examples: [make_example(id: "[1:3]", description: "validates subject", classification: :order_dependent)])
        ]
        backlog = ["spec/models/ticket_spec.rb ===> validates subject"]
        described_class.write_artifacts_with_backlog(results, output_dir: output_dir, random_runs: random_runs, backlog: backlog)

        expect(read_artifact("order_dependency_detected.txt")).to eq("false\n")
        expect(read_artifact("new_failing_specs.txt")).to eq("")
        detailed = parse_json_artifact("order_check_detailed.json")
        expect(detailed["files"]["spec/models/ticket_spec.rb"]["blocks_pr"]).to be false
        expect(detailed["files"]["spec/models/ticket_spec.rb"]["has_new_failures"]).to be false
        html = read_artifact("order_check_report.html")
        expect(html).to include("All failures are in backlog - NOT blocking PR")
      end

      it '7. Mixed new + backlogged in same file (Blocks PR)' do
        results = [
          make_result(file: "spec/models/ticket_spec.rb", classification: :order_dependent,
            random_results: [{ seed: 12345, status: :fail }],
            examples: [
              make_example(id: "[1:3]", description: "backlogged example", classification: :order_dependent),
              make_example(id: "[1:7]", description: "new failing example", classification: :order_dependent)
            ])
        ]
        backlog = ["spec/models/ticket_spec.rb ===> backlogged example"]
        described_class.write_artifacts_with_backlog(results, output_dir: output_dir, random_runs: random_runs, backlog: backlog)

        expect(read_artifact("order_dependency_detected.txt")).to eq("true\n")
        detailed = parse_json_artifact("order_check_detailed.json")
        expect(detailed["files"]["spec/models/ticket_spec.rb"]["blocks_pr"]).to be true
        expect(detailed["files"]["spec/models/ticket_spec.rb"]["new_failing_count"]).to eq(1)
        expect(detailed["files"]["spec/models/ticket_spec.rb"]["backlogged_count"]).to eq(1)
      end

      it '8. Backlog format variations (spec/path vs ./spec/path)' do
        results = [
          make_result(file: "spec/models/ticket_spec.rb", classification: :order_dependent,
            random_results: [{ seed: 12345, status: :fail }],
            examples: [make_example(id: "[1:3]", description: "validates subject", classification: :order_dependent)])
        ]
        backlog = ["./spec/models/ticket_spec.rb ===> validates subject"]
        described_class.write_artifacts_with_backlog(results, output_dir: output_dir, random_runs: random_runs, backlog: backlog)

        expect(read_artifact("order_dependency_detected.txt")).to eq("false\n")
        detailed = parse_json_artifact("order_check_detailed.json")
        expect(detailed["files"]["spec/models/ticket_spec.rb"]["blocks_pr"]).to be false
      end

      it '9. Spec crashes (no report.json / no examples - Blocks PR)' do
        results = [
          make_result(file: "spec/models/crash_spec.rb", classification: :broken, defined_status: :fail, examples: [])
        ]
        described_class.write_artifacts_with_backlog(results, output_dir: output_dir, random_runs: random_runs)

        expect(read_artifact("order_dependency_detected.txt")).to eq("true\n")
        expect(read_artifact("new_failing_specs.txt")).to eq("spec/models/crash_spec.rb\n")
        detailed = parse_json_artifact("order_check_detailed.json")
        expect(detailed["files"]["spec/models/crash_spec.rb"]["blocks_pr"]).to be true
        expect(detailed["files"]["spec/models/crash_spec.rb"]["has_new_failures"]).to be true
      end

      it '10. Empty backlog (All failures treated as New)' do
        results = [
          make_result(file: "spec/models/ticket_spec.rb", classification: :order_dependent,
            random_results: [{ seed: 12345, status: :fail }])
        ]
        described_class.write_artifacts_with_backlog(results, output_dir: output_dir, random_runs: random_runs, backlog: [])

        expect(read_artifact("order_dependency_detected.txt")).to eq("true\n")
        detailed = parse_json_artifact("order_check_detailed.json")
        expect(detailed["files"]["spec/models/ticket_spec.rb"]["blocks_pr"]).to be true
      end

      it '11. Integration spec (reproduce cmd includes --tag type:request)' do
        results = [
          make_result(file: "spec/integration/tickets_spec.rb", classification: :order_dependent,
            random_results: [{ seed: 12345, status: :fail }])
        ]
        described_class.write_artifacts_with_backlog(results, output_dir: output_dir, random_runs: random_runs)

        min_repro = read_artifact("min_repro_commands.txt")
        expect(min_repro).to include("--tag type:request")
        expect(min_repro).to include("spec/integration/tickets_spec.rb")
        expect(min_repro).to include("--order random:12345")
        json_cmds = parse_json_artifact("min_repro_commands.json")
        cmd = json_cmds["spec/integration/tickets_spec.rb"]["random_12345"]
        expect(cmd).to include("--tag type:request")
      end

      it '12. Unit spec (reproduce cmd includes --tag type:unit)' do
        results = [
          make_result(file: "unit/foo_spec.rb", classification: :order_dependent,
            random_results: [{ seed: 54321, status: :fail }])
        ]
        described_class.write_artifacts_with_backlog(results, output_dir: output_dir, random_runs: random_runs)

        min_repro = read_artifact("min_repro_commands.txt")
        expect(min_repro).to include("--tag type:unit")
        expect(min_repro).to include("unit/foo_spec.rb")
        json_cmds = parse_json_artifact("min_repro_commands.json")
        cmd = json_cmds["unit/foo_spec.rb"]["random_54321"]
        expect(cmd).to include("--tag type:unit")
      end

      it '13. Example-level re-evaluation overrides file-level (Does not block PR)' do
        results = [
          make_result(file: "spec/models/ticket_spec.rb", classification: :order_dependent,
            random_results: [{ seed: 12345, status: :fail }],
            examples: [
              make_example(id: "[1:3]", description: "failing example A", classification: :order_dependent),
              make_example(id: "[1:7]", description: "failing example B", classification: :order_dependent)
            ])
        ]
        backlog = [
          "spec/models/ticket_spec.rb ===> failing example A",
          "spec/models/ticket_spec.rb ===> failing example B"
        ]
        described_class.write_artifacts_with_backlog(results, output_dir: output_dir, random_runs: random_runs, backlog: backlog)

        expect(read_artifact("order_dependency_detected.txt")).to eq("false\n")
        detailed = parse_json_artifact("order_check_detailed.json")
        expect(detailed["files"]["spec/models/ticket_spec.rb"]["blocks_pr"]).to be false
        expect(detailed["files"]["spec/models/ticket_spec.rb"]["new_failing_count"]).to eq(0)
        expect(detailed["files"]["spec/models/ticket_spec.rb"]["backlogged_count"]).to eq(2)
      end
    end
  end

  describe WithinFileOrderCheck::GitDiff do
    describe '.detect_base_branch' do
      it 'returns prestaging if it exists' do
        allow(described_class).to receive(:system).with(/prestaging/).and_return(true)
        expect(described_class.detect_base_branch).to eq('prestaging')
      end

      it 'returns main if prestaging does not exist' do
        allow(described_class).to receive(:system).with(/prestaging/).and_return(false)
        allow(described_class).to receive(:system).with(/main/).and_return(true)
        expect(described_class.detect_base_branch).to eq('main')
      end

      it 'defaults to main if neither exists' do
        allow(described_class).to receive(:system).and_return(false)
        expect(described_class.detect_base_branch).to eq('main')
      end
    end
  end
end
