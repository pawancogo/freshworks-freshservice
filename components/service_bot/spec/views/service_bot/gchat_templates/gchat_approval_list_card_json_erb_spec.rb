# frozen_string_literal: true

require 'spec_helper'

describe 'gchat_approval_list_card.json.erb', type: :view do
  let(:approval_view) do
    {
      approval_id: 101,
      human_display_id: 'TKT-101',
      subject: 'Need access',
      created_at: 'Apr 22, 2026 10:00 AM',
      ticket_url: 'https://example.com/tickets/101',
      requested_for_name: 'Alice',
      approval_requested_by: nil,
      assigned_to: 'Manager Mary'
    }
  end

  def render(template_params)
    SlackBlockKitBuilder.render(params: template_params, template: :gchat_approval_list_card)
  end

  it 'wraps the body in an UPDATE_MESSAGE actionResponse and one card' do
    result = render(count: 1, message_approval_ids: [101],
                    approvals: [{ state: 'actionable', approval: approval_view }])
    expect(result.dig('actionResponse', 'type')).to eq('UPDATE_MESSAGE')
    expect(result['cardsV2'].size).to eq(1)
  end

  it 'emits a header section followed by one section per approval' do
    result = render(count: 2, message_approval_ids: [101, 102],
                    approvals: [
                      { state: 'actionable', approval: approval_view },
                      { state: 'unavailable' }
                    ])
    sections = result.dig('cardsV2', 0, 'card', 'sections')
    expect(sections.size).to eq(3)
    expect(sections.first.dig('widgets', 0, 'decoratedText', 'text')).to include('2')
  end

  it 'renders approve/reject buttons for an actionable section with the click value double-encoded' do
    result = render(count: 1, message_approval_ids: [101],
                    approvals: [{ state: 'actionable', approval: approval_view }])
    section = result.dig('cardsV2', 0, 'card', 'sections', 1)
    button_list = section['widgets'].last['buttonList']
    approve, _separator, reject = button_list['buttons']

    expect(approve.dig('onClick', 'action', 'function')).to eq('FS_SERVICE_BOT_GCHAT_OPEN_APPROVE_MODAL_IN_DM')
    expect(approve.dig('onClick', 'action', 'interaction')).to eq('OPEN_DIALOG')
    raw = approve.dig('onClick', 'action', 'parameters').first['value']
    # GChat expects +parameters[].value+ to be a JSON-encoded *string*; make sure
    # the partial preserves that envelope (single JSON.parse yields the inner Hash).
    expect(JSON.parse(raw)).to eq('approval_id' => 101, 'message_approval_ids' => [101])

    expect(reject.dig('onClick', 'action', 'function')).to eq('FS_SERVICE_BOT_GCHAT_OPEN_REJECT_MODAL_IN_DM')
  end

  # Visual parity with the initial +static_actions/gchat_approval_list+ render: the
  # rebuild path should keep BORDERLESS green/red buttons with material icons and a
  # disabled +|+ separator, otherwise the un-acted rows look "changed" after one
  # approval is acted on.
  it 'matches the initial render styling: BORDERLESS approve | separator | reject with material icons' do
    result = render(count: 1, message_approval_ids: [101],
                    approvals: [{ state: 'actionable', approval: approval_view }])
    buttons = result.dig('cardsV2', 0, 'card', 'sections', 1, 'widgets', -1, 'buttonList', 'buttons')
    expect(buttons.size).to eq(3)

    approve, separator, reject = buttons
    expect(approve['type']).to eq('BORDERLESS')
    expect(approve['text']).to include("color='#137333'").and include(I18n.t('integrations.service_bot.gchat.approve'))
    expect(approve.dig('icon', 'materialIcon', 'name')).to eq('check')

    expect(separator['type']).to eq('BORDERLESS')
    expect(separator['disabled']).to be(true)
    expect(separator['text']).to include('|')
    expect(separator.dig('onClick', 'openLink', 'url')).to eq(approval_view[:ticket_url])

    expect(reject['type']).to eq('BORDERLESS')
    expect(reject['text']).to include("color='#C5221F'").and include(I18n.t('integrations.service_bot.gchat.reject'))
    expect(reject.dig('icon', 'materialIcon', 'name')).to eq('close')
  end

  it 'renders a rejected status chip for a completed section with chip: :rejected' do
    result = render(count: 1, message_approval_ids: [101],
                    approvals: [{ state: 'completed', chip: :rejected, approval: approval_view }])
    chip = result.dig('cardsV2', 0, 'card', 'sections', 1, 'widgets', -1, 'chipList', 'chips', 0)
    expect(chip['label']).to eq(I18n.t('integrations.service_bot.gchat.approval_completed_rejected'))
    expect(chip.dig('icon', 'materialIcon', 'name')).to eq('cancel')
    expect(chip['disabled']).to be(true)
  end

  it 'renders an approved status chip for any non-:rejected token (including string "approved")' do
    result = render(count: 1, message_approval_ids: [101],
                    approvals: [{ state: 'completed', chip: 'approved', approval: approval_view }])
    chip = result.dig('cardsV2', 0, 'card', 'sections', 1, 'widgets', -1, 'chipList', 'chips', 0)
    expect(chip['label']).to eq(I18n.t('integrations.service_bot.gchat.approval_completed_approved'))
    expect(chip.dig('icon', 'materialIcon', 'name')).to eq('check_circle')
  end

  it 'renders only the unavailable copy (no buttons / chip) for state: unavailable' do
    result = render(count: 1, message_approval_ids: [101],
                    approvals: [{ state: 'unavailable' }])
    section = result.dig('cardsV2', 0, 'card', 'sections', 1)
    expect(section['widgets'].size).to eq(1)
    expect(section.dig('widgets', 0, 'decoratedText', 'text'))
      .to eq(I18n.t('integrations.service_bot.gchat.approval_row_unavailable'))
  end

  it 'falls back to the em-dash placeholder when both requested_for_name and approval_requested_by are blank' do
    blank = approval_view.merge(requested_for_name: '', approval_requested_by: nil)
    result = render(count: 1, message_approval_ids: [101],
                    approvals: [{ state: 'actionable', approval: blank }])
    first_text = result.dig('cardsV2', 0, 'card', 'sections', 1, 'widgets', 0, 'decoratedText', 'text')
    expect(first_text).to eq('Request for — :')
  end

  it 'truncates subjects longer than 40 characters in the ticket button label' do
    long = approval_view.merge(subject: 'A' * 80)
    result = render(count: 1, message_approval_ids: [101],
                    approvals: [{ state: 'actionable', approval: long }])
    button_text = result.dig('cardsV2', 0, 'card', 'sections', 1, 'widgets', 1, 'buttonList', 'buttons', 0, 'text')
    expect(button_text.length).to be <= ('[#TKT-101] '.length + 40)
  end
end
