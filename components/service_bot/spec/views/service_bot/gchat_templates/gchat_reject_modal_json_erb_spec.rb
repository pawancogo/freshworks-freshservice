# frozen_string_literal: true

require 'spec_helper'

describe 'gchat_reject_modal.json.erb', type: :view do
  let(:submit_payload) { { approval_id: 101, message_approval_ids: [101, 102] } }

  def render(extra_params = {})
    SlackBlockKitBuilder.render(params: { submit_payload: submit_payload }.merge(extra_params),
                                template: :gchat_reject_modal)
  end

  it 'wraps the dialog in an actionResponse of type DIALOG' do
    expect(render.dig('actionResponse', 'type')).to eq('DIALOG')
  end

  it 'renders a single body section with the Remark header when no error_message is supplied' do
    sections = render.dig('actionResponse', 'dialogAction', 'dialog', 'body', 'sections')
    expect(sections.size).to eq(1)
    expect(sections.first['header']).to eq('Remark')
  end

  it 'labels the remark textInput as mandatory so the user knows reject requires a remark' do
    widgets = render.dig('actionResponse', 'dialogAction', 'dialog', 'body', 'sections', 0, 'widgets')
    text_input = widgets.find { |w| w['textInput'] }['textInput']
    expect(text_input).to include(
      'name' => 'approval_remark',
      'type' => 'MULTIPLE_LINE',
      'label' => I18n.t('integrations.slack_template.add_remark_mandatory')
    )
    expect(text_input).not_to have_key('hintText')
  end

  it 'renders cancel as BORDERLESS and reject as FILLED in destructive red' do
    widgets = render.dig('actionResponse', 'dialogAction', 'dialog', 'body', 'sections', 0, 'widgets')
    cancel, reject = widgets.find { |w| w['buttonList'] }.dig('buttonList', 'buttons')

    expect(cancel).to include('type' => 'BORDERLESS')
    expect(cancel.dig('onClick', 'action', 'function')).to eq('CANCEL_DIALOG')

    expect(reject).to include('type' => 'FILLED')
    expect(reject['color']).to eq('red' => 0.82, 'green' => 0.16, 'blue' => 0.16)
    expect(reject.dig('onClick', 'action', 'function')).to eq('FS_SERVICE_BOT_GCHAT_APPROVAL_REJECT_IN_DM')
  end

  it 'double-encodes the submit payload (GChat expects parameters[].value as a JSON string)' do
    widgets = render.dig('actionResponse', 'dialogAction', 'dialog', 'body', 'sections', 0, 'widgets')
    reject = widgets.find { |w| w['buttonList'] }.dig('buttonList', 'buttons')[1]
    raw = reject.dig('onClick', 'action', 'parameters').first['value']

    expect(raw).to be_a(String)
    expect(JSON.parse(raw)).to eq('approval_id' => 101, 'message_approval_ids' => [101, 102])
  end

  # Slack parity: when the remark is missing, Slack's UI surfaces an inline
  # "this field is required" error attached to the same input block. GChat does
  # not enforce required fields client-side, so we re-render the dialog with the
  # error widget *inside* the Remark section, placed immediately above the
  # textInput so it reads as a field-level validation error rather than a
  # detached banner.
  describe 'when an error_message is supplied (re-render after empty-remark submission)' do
    let(:error_message) { I18n.t('integrations.slack_template.remark_required') }

    it 'keeps a single Remark section and inlines the error widget just above the textInput' do
      sections = render(error_message: error_message).dig('actionResponse', 'dialogAction', 'dialog', 'body', 'sections')
      expect(sections.size).to eq(1)
      expect(sections.first['header']).to eq('Remark')

      widgets = sections.first['widgets']
      error_idx = widgets.index { |w| w['decoratedText']&.dig('text')&.include?(error_message) }
      input_idx = widgets.index { |w| w['textInput'] }
      expect(error_idx).not_to be_nil
      expect(input_idx).not_to be_nil
      expect(error_idx).to be < input_idx
    end

    it 'styles the inline error in destructive red so it reads as a field validation error' do
      sections = render(error_message: error_message).dig('actionResponse', 'dialogAction', 'dialog', 'body', 'sections')
      error_text = sections.first['widgets'].find { |w| w['decoratedText']&.dig('text')&.include?(error_message) }
                                            .dig('decoratedText', 'text')
      expect(error_text).to include("color='#C5221F'")
    end

    it 'html-escapes the error message to avoid breaking the JSON when it contains markup' do
      raw_xss = '<script>alert(1)</script>'
      sections = render(error_message: raw_xss).dig('actionResponse', 'dialogAction', 'dialog', 'body', 'sections')
      error_text = sections.first['widgets'].find { |w| w['decoratedText'] }.dig('decoratedText', 'text')
      expect(error_text).to include('&lt;script&gt;alert(1)&lt;/script&gt;')
      expect(error_text).not_to include('<script>')
    end

    it 'still wires the reject submit so the user can re-submit with a remark' do
      sections = render(error_message: error_message).dig('actionResponse', 'dialogAction', 'dialog', 'body', 'sections')
      buttons = sections.first['widgets'].find { |w| w['buttonList'] }.dig('buttonList', 'buttons')
      expect(buttons[1].dig('onClick', 'action', 'function')).to eq('FS_SERVICE_BOT_GCHAT_APPROVAL_REJECT_IN_DM')
    end
  end
end
