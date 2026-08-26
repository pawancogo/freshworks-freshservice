# frozen_string_literal: true

module WithinFileOrderCheck
  module CiReporterModule
  end

  CIReporter = Module.new do
    extend self

    def write_artifacts(results, output_dir:, random_runs:)
      FileUtils.mkdir_p(output_dir)

      any_failure = results.any? { |r| r.classification != :clean }
      order_dep_detected = any_failure  # Without backlog, any failure blocks
      new_failing_files = results.filter_map { |r| r.file if r.classification != :clean }

      write_order_dependency_detected(output_dir, order_dep_detected)
      write_new_failing_specs(output_dir, new_failing_files)
      write_min_repro_commands(results, output_dir)
      write_order_check_detailed(results, output_dir, random_runs: random_runs)
      write_order_check_report_html(results, output_dir, random_runs: random_runs, new_failing_files: new_failing_files)
      write_summary_flags(output_dir, order_dependency_detected: order_dep_detected, order_check_failed: any_failure)
      print_artifact_summary(results)
    end

    def print_artifact_summary(results)
      order_dep_files = results.filter_map { |r| r.file if r.classification == :order_dependent }
      broken_files = results.filter_map { |r| r.file if r.classification == :broken }

      if order_dep_files.any?
        $stderr.puts "Order-dependent files (PR-blocking):"
        order_dep_files.each { |f| $stderr.puts "  - #{f}" }
      end
      return unless broken_files.any?

      $stderr.puts "Broken-in-defined-order files (NOT PR-blocking):"
      broken_files.each { |f| $stderr.puts "  - #{f}" }
    end

    def write_order_dependency_detected(output_dir, value)
      File.write(File.join(output_dir, "order_dependency_detected.txt"), "#{value}\n")
    end

    def write_new_failing_specs(output_dir, files)
      content = files.empty? ? "" : "#{files.join("\n")}\n"
      File.write(File.join(output_dir, "new_failing_specs.txt"), content)
    end

    def write_min_repro_commands(results, output_dir)
      txt_lines = []
      json_data = {}

      results.each do |result|
        next if result.classification == :clean

        tag = SpecFilter.spec_type_tag(result.file)
        tag_str = tag ? "#{tag} " : ""
        txt_lines << "### #{result.file}"

        per_run = {}
        if result.classification == :broken
          txt_lines << "# Spec has failures in defined order - fix the underlying issue, or if it is a known consistent failure mark as xit, and retrigger. Random commands omitted."
          cmd = "DISABLE_SIMPLECOV=true bundle exec rspec #{tag_str}#{result.file} --order defined"
          txt_lines << "- defined_order: #{cmd}"
          per_run["defined_order"] = cmd
        elsif result.classification == :order_dependent || result.classification == :intermittent
          result.random_results.each do |rr|
            next if rr[:status] == :pass
            run_key = "random_#{rr[:seed]}"
            cmd = "DISABLE_SIMPLECOV=true bundle exec rspec #{tag_str}#{result.file} --order random:#{rr[:seed]}"
            txt_lines << "- #{run_key}: #{cmd}"
            txt_lines << "  # Add --bisect=verbose to find minimal example pair"
            per_run[run_key] = cmd
          end
        end

        txt_lines << ""
        json_data[result.file] = per_run
      end

      File.write(File.join(output_dir, "min_repro_commands.txt"), txt_lines.join("\n") + "\n")
      File.write(File.join(output_dir, "min_repro_commands.json"), JSON.pretty_generate(json_data) + "\n")
    end

    def write_order_check_detailed(results, output_dir, random_runs:)
      detailed_report = {
        timestamp: Time.now.iso8601,
        files_checked: results.size,
        random_runs: random_runs,
        summary: {
          total_files: results.size,
          order_dependent_count: results.count { |r| r.classification == :order_dependent },
          broken_count: results.count { |r| r.classification == :broken },
          intermittent_count: results.count { |r| r.classification == :intermittent },
          clean_count: results.count { |r| r.classification == :clean }
        },
        files: {}
      }

      results.each do |result|
        next if result.classification == :clean
        detailed_report[:files][result.file] = build_detailed_file_data(result)
      end

      File.write(File.join(output_dir, "order_check_detailed.json"), JSON.pretty_generate(detailed_report) + "\n")
    end

    def write_order_check_report_html(results, output_dir, random_runs:, new_failing_files: [], title: "Within-file Order Dependency Check")
      html = generate_html_report(results, random_runs: random_runs, new_failing_files: new_failing_files, title: title)
      File.write(File.join(output_dir, "order_check_report.html"), html)
    end

    def write_summary_flags(output_dir, order_dependency_detected:, order_check_failed:)
      flags = {
        order_dependency_detected: order_dependency_detected,
        order_check_failed: order_check_failed
      }
      File.write(File.join(output_dir, "summary_flags.json"), JSON.pretty_generate(flags) + "\n")
    end

    def generate_html_report(results, random_runs:, new_failing_files: [], title: "Within-file Order Dependency Check")
      # CSP-safe: no inline style attributes, use HTML entities for icons, <font color> only
      # Sorting: order_dependent first, then broken, then intermittent
      # Null fallback: use .to_s or || "" for all interpolated values
      red = "#d32f2f"
      orange = "#e65100"
      gray_light = "#9e9e9e"
      green = "#2e7d32"
      icon_info = "&#9432;"
      icon_warning = "&#9888;"
      icon_error = "&#128308;"
      icon_success = "&#9989;"
      icon_unknown = "&#10067;"

      escape = ->(s) { (s.nil? ? "" : s.to_s).gsub("&", "&amp;").gsub("<", "&lt;").gsub(">", "&gt;") }

      failing = results.reject { |r| r.classification == :clean }
      sort_order = { order_dependent: 0, broken: 1, intermittent: 2 }
      sorted = failing.sort_by { |r| sort_order[r.classification] || 3 }

      buf = []
      buf << "<!doctype html><html><head><meta charset='utf-8'/><title>#{escape.call(title)}</title></head><body>"
      buf << "<h2>#{escape.call(title)}</h2>"
      buf << "<p><b>Files checked:</b> #{results.size}</p>"

      new_count = new_failing_files.size
      if new_count > 0
        buf << "<p><font color='#{red}'><b>NEW failing files: #{new_count}</b> (BLOCKS PR)</font></p>"
      else
        buf << "<p><font color='#{green}'>#{icon_success} All files passed in all orderings!</font></p>"
      end

      buf << "<br/><details><summary><b>#{icon_info} How to use this report</b></summary><blockquote>"
      buf << "<h4>What this report shows</h4>"
      buf << "<p>Each spec file was run in <b>defined</b> and <b>random</b> orderings. Only failing files are shown.</p>"
      buf << "<h4>Classification types</h4><ul>"
      buf << "<li><b>ORDER DEPENDENCY</b> &rarr; Passed in defined order but failed in random.</li>"
      buf << "<li><b>BROKEN</b> &rarr; Fails in defined order. Fix the spec or mark as <code>xit</code>.</li>"
      buf << "<li><b>INTERMITTENT</b> &rarr; Passed defined but failed all random runs.</li>"
      buf << "</ul></blockquote></details><br/><hr/><br/>"

      sorted.each do |result|
        classification = (result.classification || :unknown).to_s
        blocks_pr = result.classification == :order_dependent || result.classification == :intermittent || result.classification == :broken
        reproduce_cmd = build_reproduce_cmd(result) || ""
        examples = result.examples || []

        icon = case classification
        when "order_dependent" then icon_error
        when "broken", "intermittent" then icon_warning
        else icon_unknown
        end

        label = classification.upcase
        label += " (BLOCKS PR)" if blocks_pr
        open_attr = blocks_pr ? " open" : ""

        buf << "<details#{open_attr}><summary>#{icon} <b>#{escape.call(result.file)}</b> &mdash; <font color='#{blocks_pr ? red : orange}'>#{escape.call(label)}</font></summary>"
        buf << "<blockquote>"

        buf << "<p><b>Reproduce:</b></p><pre><code>#{escape.call(reproduce_cmd)}</code></pre>" if reproduce_cmd != ""

        random_results = result.random_results || []
        if random_results.any? && classification != "broken"
          pass_count = random_results.count { |rr| rr[:status] == :pass }
          fail_count = random_results.size - pass_count
          buf << "<p>Random runs: #{pass_count} passed, <font color='#{red}'>#{fail_count} failed</font> out of #{random_results.size}</p>"
        end

        failed_examples = examples.select { |ex| ex.classification != :clean }
        if failed_examples.any?
          buf << "<details open><summary><b>Failing examples (#{failed_examples.size})</b></summary><ul>"
          failed_examples.each do |ex|
            ex_id = escape.call(ex.id)
            ex_desc = escape.call(ex.description)
            failed_seeds = (ex.random_statuses || []).filter_map { |rs| rs[:seed] if rs[:status] == :failed }
            seed_str = failed_seeds.any? ? " <font color='#{gray_light}'>(failed seeds: #{failed_seeds.join(", ")})</font>" : ""
            buf << "<li>#{icon_warning} <code>#{ex_id}</code> &mdash; #{ex_desc}#{seed_str}</li>"
          end
          buf << "</ul></details>"
        end

        if classification == "order_dependent"
          buf << "<p><b>Tip:</b> Add <code>--bisect=verbose</code> to find minimal example pair.</p>"
        elsif classification == "broken"
          buf << "<p><b>Fix the underlying issue</b>, or mark examples as <code>xit</code>, then retrigger.</p>"
        end

        buf << "</blockquote></details><br/>"
      end

      buf << "</body></html>"
      buf.join
    end

    def build_detailed_file_data(result)
      file_data = {
        classification: result.classification.to_s,
        blocks_pr: result.classification == :order_dependent || result.classification == :intermittent,
        defined_status: result.defined_status.to_s,
        random_results: result.random_results.map { |rr| { seed: rr[:seed], status: rr[:status].to_s } },
        reproduce_cmd: build_reproduce_cmd(result),
        examples: []
      }

      if result.examples&.any?
        result.examples.each do |ex|
          next if ex.classification == :clean
          file_data[:examples] << {
            id: ex.id,
            description: ex.description,
            classification: ex.classification.to_s,
            defined_status: ex.defined_status.to_s,
            random_statuses: ex.random_statuses.map { |rs| { seed: rs[:seed], status: rs[:status].to_s } }
          }
        end
      end
      file_data
    end

    def build_reproduce_cmd(result)
      tag = SpecFilter.spec_type_tag(result.file)
      tag_str = tag ? "#{tag} " : ""

      if result.classification == :broken
        "DISABLE_SIMPLECOV=true bundle exec rspec #{tag_str}#{result.file} --order defined"
      else
        first_fail = result.random_results.find { |rr| rr[:status] == :fail }
        first_fail ? "DISABLE_SIMPLECOV=true bundle exec rspec #{tag_str}#{result.file} --order random:#{first_fail[:seed]}" : ""
      end
    end

    # Backlog-aware artifact writer. backlog: array of "spec/path ===> Full example description"
    # or "spec/path" (file-level). Supports both "spec/path" and "./spec/path" formats.
    # order_dependency_detected.txt = true only when there are NEW failures (not all in backlog).
    def write_artifacts_with_backlog(results, output_dir:, random_runs:, backlog: [], title: "Within-file Order Dependency Check", branch: nil, meta: nil)
      FileUtils.mkdir_p(output_dir)

      backlog_set = build_backlog_set(backlog)
      any_failure = results.any? { |r| r.classification != :clean }
      order_dep_detected = compute_order_dep_detected(results, backlog_set)
      new_failing_files = results.filter_map { |r| r.file if r.classification != :clean && new_failures?(r, backlog_set) }

      write_order_dependency_detected(output_dir, order_dep_detected)
      write_new_failing_specs(output_dir, new_failing_files)
      write_min_repro_commands(results, output_dir)
      write_order_check_detailed_with_backlog(results, output_dir, random_runs: random_runs, backlog_set: backlog_set)
      write_order_check_report_html_with_backlog(results, output_dir, random_runs: random_runs, backlog_set: backlog_set, new_failing_files: new_failing_files, title: title)
      write_summary_flags(output_dir, order_dependency_detected: order_dep_detected, order_check_failed: any_failure)
      print_artifact_summary_with_backlog(results, backlog_set)
    end

    def build_backlog_set(backlog)
      Set.new(backlog.to_a.select { |e| e.to_s.include?(" ===> ") })
    end

    def example_in_backlog?(spec_file, example_desc, backlog_set)
      return false if backlog_set.empty?
      norm = SpecFilter.normalize(spec_file)
      key1 = "#{norm} ===> #{example_desc}"
      key2 = "./#{norm} ===> #{example_desc}"
      backlog_set.include?(key1) || backlog_set.include?(key2)
    end

    def compute_order_dep_detected(results, backlog_set)
      results.any? do |r|
        next false if r.classification == :clean
        new_failures?(r, backlog_set)
      end
    end

    def new_failures?(result, backlog_set)
      if result.examples&.any?
        failing = result.examples.select { |ex| ex.classification != :clean }
        failing.any? { |ex| !example_in_backlog?(result.file, ex.description, backlog_set) }
      else
        # No examples (spec crashed / no report.json) -> treat as NEW (blocks PR)
        true
      end
    end

    def write_order_check_detailed_with_backlog(results, output_dir, random_runs:, backlog_set:)
      detailed_report = {
        timestamp: Time.now.iso8601,
        files_checked: results.size,
        random_runs: random_runs,
        summary: {},
        files: {}
      }

      new_count = 0
      backlog_count = 0
      files_with_new = 0

      results.each do |result|
        next if result.classification == :clean
        file_data, new_n, backlog_n = build_detailed_file_data_with_backlog(result, backlog_set)
        detailed_report[:files][result.file] = file_data
        new_count += new_n
        backlog_count += backlog_n
        files_with_new += 1 if file_data[:has_new_failures]
      end

      detailed_report[:summary] = {
        total_files: results.size,
        order_dependent_count: results.count { |r| r.classification == :order_dependent },
        broken_count: results.count { |r| r.classification == :broken },
        intermittent_count: results.count { |r| r.classification == :intermittent },
        clean_count: results.count { |r| r.classification == :clean },
        files_with_new_failures: files_with_new,
        total_new_failing_examples: new_count,
        total_backlogged_examples: backlog_count
      }

      File.write(File.join(output_dir, "order_check_detailed.json"), JSON.pretty_generate(detailed_report) + "\n")
    end

    def write_order_check_report_html_with_backlog(results, output_dir, random_runs:, backlog_set:, new_failing_files: [], title: "Within-file Order Dependency Check")
      files_map = {}
      results.each do |result|
        next if result.classification == :clean
        file_data, = build_detailed_file_data_with_backlog(result, backlog_set)
        files_map[result.file] = file_data
      end
      html = generate_html_report_with_backlog(results, files_map: files_map, random_runs: random_runs, new_failing_files: new_failing_files, title: title)
      File.write(File.join(output_dir, "order_check_report.html"), html)
    end

    def generate_html_report_with_backlog(results, files_map:, random_runs:, new_failing_files: [], title: "Within-file Order Dependency Check")
      red = "#d32f2f"
      orange = "#e65100"
      gray_light = "#9e9e9e"
      green = "#2e7d32"
      icon_info = "&#9432;"
      icon_warning = "&#9888;"
      icon_error = "&#128308;"
      icon_success = "&#9989;"

      escape = ->(s) { (s.nil? ? "" : s.to_s).gsub("&", "&amp;").gsub("<", "&lt;").gsub(">", "&gt;") }

      sort_order = { order_dependent: 0, broken: 1, intermittent: 2 }
      sorted = files_map.to_a.sort_by { |_f, d| sort_order[(d[:classification] || "unknown").to_sym] || 3 }

      buf = []
      buf << "<!doctype html><html><head><meta charset='utf-8'/><title>#{escape.call(title)}</title></head><body>"
      buf << "<h2>#{escape.call(title)}</h2>"
      buf << "<p><b>Files checked:</b> #{results.size}</p>"

      new_count = new_failing_files.size
      total_new = files_map.values.sum { |d| d[:new_failing_count] || 0 }
      total_backlog = files_map.values.sum { |d| d[:backlogged_count] || 0 }

      if new_count > 0
        buf << "<p><font color='#{red}'><b>NEW failing files: #{new_count}</b> (BLOCKS PR)</font></p>"
        buf << "<p><font color='#{red}'>  └─ #{total_new} NEW failing example(s)</font></p>"
      end
      buf << "<p><font color='#{orange}'>#{icon_warning} Backlogged examples: #{total_backlog}</font> (pre-existing, NOT blocking)</p>" if total_backlog > 0
      if new_count == 0 && total_backlog > 0
        buf << "<p><font color='#{green}'>#{icon_success} All failures are in backlog - NOT blocking PR!</font></p>"
      elsif new_count == 0 && total_backlog == 0
        buf << "<p><font color='#{green}'>#{icon_success} All files passed in all orderings!</font></p>"
      end

      buf << "<br/><details><summary><b>#{icon_info} How to use this report</b></summary><blockquote>"
      buf << "<h4>What this report shows</h4>"
      buf << "<p>Each spec file was run in <b>defined</b> and <b>random</b> orderings. Only failing files are shown.</p>"
      buf << "<h4>Classification types</h4><ul>"
      buf << "<li><b>ORDER DEPENDENCY</b> &rarr; Passed in defined order but failed in random.</li>"
      buf << "<li><b>BROKEN</b> &rarr; Fails in defined order. Fix the spec or mark as <code>xit</code>.</li>"
      buf << "<li><b>INTERMITTENT</b> &rarr; Passed defined but failed all random runs.</li>"
      buf << "</ul></blockquote></details><br/><hr/><br/>"

      sorted.each do |spec_file, data|
        classification = (data[:classification] || "unknown").to_s
        has_new = data[:has_new_failures] || false
        blocks_pr = has_new
        reproduce_cmd = data[:reproduce_cmd] || ""
        examples = data[:examples] || []
        random_results = data[:random_results] || []

        new_examples = examples.select { |ex| !(ex[:in_backlog]) }
        backlogged_examples = examples.select { |ex| ex[:in_backlog] }

        label_suffix = if has_new && (data[:backlogged_count] || 0) > 0
          " (#{data[:new_failing_count] || 0} NEW, #{data[:backlogged_count] || 0} in backlog)"
        elsif !has_new && (data[:backlogged_count] || 0) > 0
          " (all #{data[:backlogged_count]} in backlog - NOT blocking)"
        elsif has_new
          " (#{data[:new_failing_count] || 0} NEW failures)"
        else
          ""
        end

        icon = has_new ? icon_error : icon_warning
        label = "#{classification.upcase}#{label_suffix}"
        color = has_new ? red : orange
        open_attr = blocks_pr ? " open" : ""

        buf << "<details#{open_attr}><summary>#{icon} <b>#{escape.call(spec_file)}</b> &mdash; <font color='#{color}'>#{escape.call(label)}</font></summary>"
        buf << "<blockquote>"

        buf << "<p><b>Reproduce:</b></p><pre><code>#{escape.call(reproduce_cmd)}</code></pre>" if reproduce_cmd != ""

        if random_results.any? && classification != "broken"
          pass_count = random_results.count { |rr| (rr[:status] || "").to_s == "pass" }
          fail_count = random_results.size - pass_count
          buf << "<p>Random runs: #{pass_count} passed, <font color='#{red}'>#{fail_count} failed</font> out of #{random_results.size}</p>"
        end

        if new_examples.any?
          buf << "<details open><summary><b>NEW failing examples (#{new_examples.size})</b></summary><ul>"
          new_examples.each do |ex|
            ex_id = escape.call(ex[:id])
            ex_desc = escape.call(ex[:description])
            failed_seeds = (ex[:random_statuses] || []).filter_map { |rs| rs[:seed] if (rs[:status] || "").to_s == "failed" }
            seed_str = failed_seeds.any? ? " <font color='#{gray_light}'>(failed seeds: #{failed_seeds.join(", ")})</font>" : ""
            ex_icon = ((ex[:classification] || "") == "order_dependent") ? icon_error : icon_warning
            buf << "<li>#{ex_icon} <code>#{ex_id}</code> &mdash; #{ex_desc}#{seed_str}</li>"
          end
          buf << "</ul></details>"
        end

        if backlogged_examples.any?
          buf << "<details><summary><font color='#{orange}'>Backlogged examples (#{backlogged_examples.size}) - pre-existing, NOT blocking</font></summary><ul>"
          backlogged_examples.each do |ex|
            ex_id = escape.call(ex[:id])
            ex_desc = escape.call(ex[:description])
            buf << "<li>#{icon_warning} <code>#{ex_id}</code> &mdash; #{ex_desc} <font color='#{gray_light}'>(in prestaging backlog)</font></li>"
          end
          buf << "</ul></details>"
        end

        if classification == "order_dependent"
          buf << "<p><b>Tip:</b> Add <code>--bisect=verbose</code> to find minimal example pair.</p>"
        elsif classification == "broken"
          buf << "<p><b>Fix the underlying issue</b>, or mark examples as <code>xit</code>, then retrigger.</p>"
        end

        buf << "</blockquote></details><br/>"
      end

      buf << "</body></html>"
      buf.join
    end

    def build_detailed_file_data_with_backlog(result, backlog_set)
      has_new = new_failures?(result, backlog_set)
      file_data = {
        classification: result.classification.to_s,
        blocks_pr: has_new,
        has_new_failures: has_new,
        new_failing_count: 0,
        backlogged_count: 0,
        defined_status: result.defined_status.to_s,
        random_results: result.random_results.map { |rr| { seed: rr[:seed], status: rr[:status].to_s } },
        reproduce_cmd: build_reproduce_cmd(result),
        examples: []
      }

      new_n = 0
      backlog_n = 0

      if result.examples&.any?
        result.examples.each do |ex|
          next if ex.classification == :clean
          in_backlog = example_in_backlog?(result.file, ex.description, backlog_set)
          if in_backlog
            backlog_n += 1
          else
            new_n += 1
          end
          file_data[:examples] << {
            id: ex.id,
            description: ex.description,
            classification: ex.classification.to_s,
            defined_status: ex.defined_status.to_s,
            in_backlog: in_backlog,
            random_statuses: ex.random_statuses.map { |rs| { seed: rs[:seed], status: rs[:status].to_s } }
          }
        end
      end
      # No examples (crashed): new_n=0, backlog_n=0; has_new_failures already set

      file_data[:new_failing_count] = new_n
      file_data[:backlogged_count] = backlog_n
      [file_data, new_n, backlog_n]
    end

    def print_artifact_summary_with_backlog(results, backlog_set)
      blocking = results.select { |r| r.classification != :clean && new_failures?(r, backlog_set) }
      backlogged = results.select { |r| r.classification != :clean && !new_failures?(r, backlog_set) }

      if blocking.any?
        $stderr.puts "Order-dependent / broken / intermittent files (PR-blocking):"
        blocking.each { |r| $stderr.puts "  - #{r.file}" }
      end
      return unless backlogged.any?

      $stderr.puts "All failures in backlog (NOT PR-blocking):"
      backlogged.each { |r| $stderr.puts "  - #{r.file}" }
    end
  end
end
