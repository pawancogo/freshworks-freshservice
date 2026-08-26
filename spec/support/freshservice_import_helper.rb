# frozen_string_literal: true
module FreshserviceImportHelper
  AGENT_GROUP_FIELD_MAPPING_CSV = { name: 'Name', email: 'email', job_title: 'job title', phone: 'phone', group_name: 'group name', workspace_name: 'workspace name' }
  SOLUTION_FIELD_MAPPING_CSV = {category_name: 'Category Name', category_created_at: 'Category created time', folder_name: 'folder name', folder_visibility: 'folder visiblitiy', folder_created_at: 'folder created time', article_creator_email: 'Article creator email', article_title: 'Article title', article_description: 'Article description', article_status: 'Article status', article_type: 'article type' , article_created_at: 'article created time', article_id: 'article import id', workspace_name: 'workspace name' }
  def get_esm_itil_xml(model, workspace_id, agent_id)
    return '<?xml version="1.0" encoding="UTF-8"?>
    <itil-' + model + 's type="array">
    <' + model + '>
    <id type="integer">1</id>
    <requester-id type="integer">' + agent_id.to_s + '</requester-id>
    <planned-start-date type="dateTime">' + Time.now.getlocal.to_s + '</planned-start-date>
    <planned-end-date type="dateTime">' + (Time.now.getlocal + 10.days).to_s + '</planned-end-date>
    <subject>' + Faker::Lorem.characters(number: 10) + '</subject>
    <priority-name>Low</priority-name>
    <status-name>Open</status-name>
    <rel-type-name>Standard</rel-type-name>
    <group-id type="integer">1</group-id>
    <impact-name>Medium</impact-name>
    <risk-type>Low</risk-type>
    <' + model + '-type-name>Standard</' + model + '-type-name>
    <' + model + '-body type="Itil::' + model.capitalize + 'Body">
    <id type="integer">1</id>
    <' + model + '-id type="integer">1</' + model + '-id>
    <description>' + Faker::Lorem.characters(number: 10) + '</description>
    <description-html>' + Faker::Lorem.characters(number: 10) + '</description-html>
    </' + model + '-body>
    <itil-tasks type="array">
    <itil-task type="Itil::ItTask">
    <id type="integer">1</id>
    <user-id type="integer">' + agent_id.to_s + '</user-id>
    <status type="integer">1</status>
    <taskable-id type="integer">1</taskable-id>
    <taskable-type>Itil::' + model.capitalize + '</taskable-type>
    <due-date type="dateTime">' + (Time.now.getlocal + 10.days).to_s + '</due-date>
    <notify-before type="integer">0</notify-before>
    <deleted type="boolean">false</deleted>
    <title>' + Faker::Lorem.characters(number: 10) + '</title>
    <description>' + Faker::Lorem.characters(number: 10) + '</description>
    <dependencies-count type="integer">0</dependencies-count>
    <taskable-display-id type="integer">10</taskable-display-id>
    </itil-task>
    </itil-tasks>
    <custom_field></custom_field>
    </' + model + '>
    <' + model + '>
    <id type="integer">2</id>
    <requester-id type="integer">' + agent_id.to_s + '</requester-id>
    <planned-start-date type="dateTime">' + Time.now.getlocal.to_s + '</planned-start-date>
    <planned-end-date type="dateTime">' + (Time.now.getlocal + 10.days).to_s + '</planned-end-date>
    <subject>' + Faker::Lorem.characters(number: 10) + '</subject>
    <priority-name>Low</priority-name>
    <' + model + '-type-name>Standard</' + model + '-type-name>
    <status-name>Open</status-name>
    <rel-type-name>Standard</rel-type-name>
    <' + model + '-body type="Itil::' + model.capitalize + 'Body">
    <id type="integer">2</id>
    <' + model + '-id type="integer">2</' + model + '-id>
    <description>' + Faker::Lorem.characters(number: 10) + '</description>
    <description-html>' + Faker::Lorem.characters(number: 10) + '</description-html>
    </' + model + '-body>
    <impact-name>Medium</impact-name>
    <risk-type>Low</risk-type>
    <itil-tasks type="array">
    <itil-task type="Itil::ItTask">
    <id type="integer">2</id>
    <user-id type="integer">' + agent_id.to_s + '</user-id>
    <status type="integer">2</status>
    <taskable-id type="integer">1</taskable-id>
    <taskable-type>Itil::' + model.capitalize + '</taskable-type>
    <due-date type="dateTime">' + (Time.now.getlocal + 10.days).to_s + '</due-date>
    <notify-before type="integer">0</notify-before>
    <deleted type="boolean">false</deleted>
    <title>' + Faker::Lorem.characters(number: 10) + '</title>
    <description>' + Faker::Lorem.characters(number: 10) + '</description>
    <dependencies-count type="integer">0</dependencies-count>
    <taskable-display-id type="integer">10</taskable-display-id>
    <workspace-id type="integer">' + workspace_id.to_s + '</workspace-id>
    </itil-task>
    </itil-tasks>
    <custom_field></custom_field>
    </' + model + '>
    </itil-' + model + 's>'
  end

  def get_itil_xml(model, agent_id)
    return '<?xml version="1.0" encoding="UTF-8"?>
    <itil-' + model + 's type="array">
    <' + model + '>
    <id type="integer">1</id>
    <requester-id type="integer">' + agent_id.to_s + '</requester-id>
    <planned-start-date type="dateTime">' + Time.now.getlocal.to_s + '</planned-start-date>
    <planned-end-date type="dateTime">' + (Time.now.getlocal + 10.days).to_s + '</planned-end-date>
    <subject>' + Faker::Lorem.characters(number: 10) + '</subject>
    <priority-name>Low</priority-name>
    <status-name>Open</status-name>
    <rel-type-name>Standard</rel-type-name>
    <group-id type="integer">1</group-id>
    <impact-name>Medium</impact-name>
    <risk-type>Low</risk-type>
    <' + model + '-type-name>Standard</' + model + '-type-name>
    <' + model + '-body type="Itil::' + model.capitalize + 'Body">
    <id type="integer">1</id>
    <' + model + '-id type="integer">1</' + model + '-id>
    <description>' + Faker::Lorem.characters(number: 10) + '</description>
    <description-html>' + Faker::Lorem.characters(number: 10) + '</description-html>
    </' + model + '-body>
    <itil-tasks type="array">
    <itil-task type="Itil::ItTask">
    <id type="integer">1</id>
    <user-id type="integer">' + agent_id.to_s + '</user-id>
    <status type="integer">1</status>
    <taskable-id type="integer">1</taskable-id>
    <taskable-type>Itil::' + model.capitalize + '</taskable-type>
    <due-date type="dateTime">' + (Time.now.getlocal + 10.days).to_s + '</due-date>
    <notify-before type="integer">0</notify-before>
    <deleted type="boolean">false</deleted>
    <title>' + Faker::Lorem.characters(number: 10) + '</title>
    <description>' + Faker::Lorem.characters(number: 10) + '</description>
    <dependencies-count type="integer">0</dependencies-count>
    <taskable-display-id type="integer">10</taskable-display-id>
    </itil-task>
    </itil-tasks>
    <custom_field></custom_field>
    </' + model + '>
    </itil-' + model + 's>'
  end

  def field_mapping_for_csv_import(model)
    {
      "#{model}_id": "#{model} Id",
      requester_email: 'Requester Email',
      subject: 'Subject',
      status: 'Impact',
      priority: 'priority',
      release_type: 'type',
      description: 'Description',
      planned_start_date: 'planned start date',
      planned_end_date: 'planned end date',
      created_at: 'Created Time',
      workspace_name: 'Workspace Name'
    }
  end
end
