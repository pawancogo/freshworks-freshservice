# frozen_string_literal: true

require_relative '../../spec_helper'

# FS-358996: ReferenceForm::FieldValidation#validate_label_length must measure the
# *plain-text* length of content fields (custom_static_rich_text / content_field?)
# instead of the raw HTML string length. Service Item content fields already do this
# via Formserv::ContentFieldMethods#trim_content_details; the API-layer validator
# was diverging and rejected Froala-bloated HTML even when the visible text fit
# inside the 2000-character ceiling.
RSpec.describe ReferenceForm::FieldValidation, type: :unit do
  let(:content_limit) { described_class::CONTENT_MAX_LENGTH }

  def content_field_create_params(label:)
    {
      field_type: 'custom_static_rich_text',
      label: label,
      position: 1,
      required: false,
      field_options: {
        visible_in_portal: true,
        visible_in_agent_portal: true,
        displayed_to_requester: true,
        requester_can_edit: false,
        visible_in_public: false,
        required_for_create: false,
        required_for_closure: false,
        pdf: true,
        content_name: 'priority_sla_matrix'
      }
    }
  end

  # Reproduces the Froala output shape from the FS-358996 customer payload:
  # plain text is well under the 2000-character ceiling, but the wrapping
  # <div>/<span>/inline-style markup pushes the raw HTML well over 2000 chars.
  def froala_wrapped_label(visible_text)
    %(<div class="fr-view" style="font-family:'Open Sans',sans-serif;font-size:14px;line-height:1.6;color:#33475b;">) \
      "<span style=\"font-family:'Open Sans',sans-serif;font-size:14px;line-height:1.6;\">" \
      "#{visible_text}" \
      '</span>' \
      '</div>'
  end

  before do
    @account = Account.current || create(:account)
    @account.make_current
    @account.enable_itsm_sr_new_fields!
    @account.enable_support_v2
    allow(Current).to receive(:private_api?).and_return(true)
  end

  after do
    @account.clear_itsm_sr_new_fields!
    @account.disable_support_v2
  end

  describe '#validate_label_length for content fields (custom_static_rich_text)' do
    # Classification: High Importance
    # Type: Happy Path
    # Scenario: Content field with plain-text label below the 2000-char ceiling
    # Impact: Baseline regression guard — ensures the validator still accepts short content.
    it 'accepts a content field whose label is well below the ceiling' do
      v = described_class.new(content_field_create_params(label: 'a' * 1990), { action: :create })
      v.valid?
      expect(v.errors[:label]).to be_empty
    end

    # Classification: High Importance
    # Type: Edge Case
    # Scenario: Content field with plain-text label exceeding the 2000-char ceiling
    # Impact: Regression guard — the legitimate over-limit rejection must keep firing
    # post-fix and the error envelope (key :label, code :too_long, current_count = plain-text length)
    # must stay stable for the FE toast.
    it 'rejects a content field whose plain-text label exceeds the ceiling' do
      label = 'a' * (content_limit + 2)
      v = described_class.new(content_field_create_params(label: label), { action: :create })
      v.valid?
      label_error = v.errors.find { |e| e.attribute == :label }
      expect(label_error).not_to be_nil
      expect(label_error.type).to eq(:too_long)
      expect(label_error.options[:max_count]).to eq(content_limit)
      expect(label_error.options[:current_count]).to eq(label.length)
      expect(label_error.options[:code]).to eq(:too_long)
    end

    # Classification: High Importance
    # Type: Edge Case — the FS-358996 bug scenario
    # Scenario: Froala wraps a short visible string in <div>/<span>/inline styles so the
    # raw HTML string exceeds 2000 chars while the visible plain text is far below it.
    # Impact: Before the fix this is incorrectly rejected (the customer-visible bug);
    # after the fix it must pass because validation switches to plain-text length —
    # matching Formserv::ContentFieldMethods#trim_content_details and the Service Item
    # content-field path that already works for the same customer payload.
    it 'accepts Froala-wrapped HTML when the visible text is within the ceiling' do
      visible = 'a' * 1900
      label = froala_wrapped_label(visible)
      expect(label.length).to(be > content_limit,
        'Sanity: the Froala-wrapped label must exceed 2000 raw characters to reproduce FS-358996.')
      v = described_class.new(content_field_create_params(label: label), { action: :create })
      v.valid?
      expect(v.errors[:label]).to be_empty
    end

    # Classification: High Importance
    # Type: Edge Case — the FS-358996 boundary
    # Scenario: Froala-wrapped HTML whose visible plain text is intentionally over
    # the 2000-char ceiling. The validator must still reject it and `current_count`
    # must reflect the plain-text length (not the raw HTML length) so the FE toast
    # is meaningful for the end user.
    it 'rejects Froala-wrapped HTML when the visible text exceeds the ceiling and reports plain-text current_count' do
      visible = 'a' * (content_limit + 1)
      label = froala_wrapped_label(visible)
      v = described_class.new(content_field_create_params(label: label), { action: :create })
      v.valid?
      label_error = v.errors.find { |e| e.attribute == :label }
      expect(label_error).not_to be_nil
      expect(label_error.type).to eq(:too_long)
      expect(label_error.options[:max_count]).to eq(content_limit)
      expect(label_error.options[:current_count]).to eq(visible.length)
    end
  end

  describe '#validate_label_length for non-content fields (regression guard)' do
    # Classification: High Importance
    # Type: Edge Case
    # Scenario: Non-content field types continue to be measured by raw label length
    # against ApiConstants::MAX_LENGTH_STRING. FS-358996 must not relax the limit
    # for custom_text / custom_paragraph / custom_dropdown / etc.
    # Impact: Out-of-scope branch in the AISP must remain functionally unchanged.
    it 'keeps the existing raw-length check for non-content fields' do
      params = {
        field_type: 'custom_text',
        label: 'a' * (ApiConstants::MAX_LENGTH_STRING + 1),
        position: 1,
        required: false,
        field_options: {
          visible_in_portal: true,
          visible_in_agent_portal: true,
          displayed_to_requester: true,
          requester_can_edit: false,
          visible_in_public: false,
          required_for_create: false,
          required_for_closure: false
        }
      }
      v = described_class.new(params, { action: :create })
      v.valid?
      label_error = v.errors.find { |e| e.attribute == :label }
      expect(label_error).not_to be_nil
      expect(label_error.type).to eq(:too_long)
      expect(label_error.options[:max_count]).to eq(ApiConstants::MAX_LENGTH_STRING)
    end
  end
end
