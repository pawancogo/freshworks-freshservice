module Itil::Export::ExportHelper

  include MspContentChange
  
  def get_export_fields(workspace, export_type)
    flexi_fields = nil
    Sharding.run_on_replica do
      flexi_fields = []
      flexi_fields << workspace.send("#{export_type}_fields").category_field if Account.current.features_included?(:default_category)
      flexi_fields.concat(workspace.send("#{export_type}_fields").includes(:nested_fields).visible.custom_fields)
    end
    csv_headers = csv_field_headers(flexi_fields, export_type)
    csv_headers = csv_headers << stage_headers(workspace) if export_type == "change"
    csv_headers << analysis_export if export_type.eql?( "problem")
    csv_headers.flatten!
  end

  def stage_headers(workspace)
    hash = {:label => I18n.t("itil.release.planning.planning"), :value => Itil::ItilModelExtension::HEADING, :selected => false, :type => "nested_field heading"}
    level_arr = []
    workspace.change_planning_fields_from_cache.each do |field|
      level_arr << {label: field.label, name: "plan__#{field.name}".freeze, selected: false}
    end
    hash[:levels] =level_arr
    hash
  end

  def analysis_export
    hash = {label: I18n.t("itil.release.planning.analysis"), value: Itil::ItilModelExtension::HEADING, selected: false, type: "nested_field heading"}
    level_arr = []
    level_arr << {label: I18n.t("itil.problem.types.problem_symptom"), name: "analysis__problem_symptom".freeze, selected: false}
    level_arr << {label: I18n.t("itil.problem.types.problem_cause"), name: "analysis__problem_cause".freeze, selected: false}
    level_arr << {label: I18n.t("itil.problem.types.problem_impact"), name: "analysis__problem_impact".freeze, selected: false}
    hash[:levels] = level_arr
    hash
  end

  private

  def csv_field_headers(flexi_fields, export_type)
    csv_headers = Itil::ItilModelExtension.send("#{export_type}_csv_headers")
    csv_headers.each { |h| h[:label] = I18n.t("problem_fields.fields.department_msp") if h[:value].eql?('department_name') } if msp_enabled?
    csv_headers << flexi_fields.collect do |ff|
      {
        label: ff.translated_label,
        value: ff.name,
        type: (ff.field_type.eql?('default_category') ? 'nested_field' : ff.field_type),
        selected: false,
        levels: ff.nested_levels ? ff.translated_nested_levels : []
      }
    end
  end
end
