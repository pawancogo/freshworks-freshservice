# frozen_string_literal: true

require 'spec_helper'

describe 'gchat_approval_modal.json.erb', type: :view do
  let(:submit_payload) { { approval_id: 101, message_approval_ids: [101, 102] } }

  def render
    SlackBlockKitBuilder.render(params: { submit_payload: submit_payload },
                                template: :gchat_approval_modal)
  end

  it 'wraps the dialog in an actionResponse of type DIALOG' do
    expect(render.dig('actionResponse', 'type')).to eq('DIALOG')
  end

  it 'renders a single body section with the Remark header' do
    sections = render.dig('actionResponse', 'dialogAction', 'dialog', 'body', 'sections')
    expect(sections.size).to eq(1)
    expect(sections.first['header']).to eq('Remark')
  end

  it 'renders the remark textInput as MULTIPLE_LINE without a hintText (placeholder is the label)' do
    widgets = render.dig('actionResponse', 'dialogAction', 'dialog', 'body', 'sections', 0, 'widgets')
    text_input = widgets.find { |w| w['textInput'] }['textInput']
    expect(text_input).to include(
      'name' => 'approval_remark',
      'type' => 'MULTIPLE_LINE',
      'label' => I18n.t('integrations.slack_template.remark_placeholder')
    )
    expect(text_input).not_to have_key('hintText')
  end

  it 'renders cancel as BORDERLESS and approve as FILLED in primary blue' do
    widgets = render.dig('actionResponse', 'dialogAction', 'dialog', 'body', 'sections', 0, 'widgets')
    cancel, approve = widgets.find { |w| w['buttonList'] }.dig('buttonList', 'buttons')

    expect(cancel).to include('type' => 'BORDERLESS')
    expect(cancel.dig('onClick', 'action', 'function')).to eq('CANCEL_DIALOG')

    expect(approve).to include('type' => 'FILLED')
    expect(approve['color']).to eq('red' => 0.2, 'green' => 0.47, 'blue' => 0.95)
    expect(approve.dig('onClick', 'action', 'function')).to eq('FS_SERVICE_BOT_GCHAT_APPROVAL_APPROVE_IN_DM')
  end

  it 'double-encodes the submit payload (GChat expects parameters[].value as a JSON string)' do
    widgets = render.dig('actionResponse', 'dialogAction', 'dialog', 'body', 'sections', 0, 'widgets')
    approve = widgets.find { |w| w['buttonList'] }.dig('buttonList', 'buttons')[1]
    raw = approve.dig('onClick', 'action', 'parameters').first['value']

    expect(raw).to be_a(String)
    expect(JSON.parse(raw)).to eq('approval_id' => 101, 'message_approval_ids' => [101, 102])
  end
end
