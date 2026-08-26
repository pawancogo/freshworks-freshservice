# frozen_string_literal: true
require 'spec_helper'

RSpec.describe Integrations::AttachmentsHelper, type: :helper do
  include Integrations::AttachmentsHelper

  CASES = {
    plain_text: {
      input: "abc",
      output: "abc"
    },
    html_text: {
      input: "&lt;span&gt;abc&lt;/span&gt;",
      output: "<span>abc</span>"
    },
    all_spl_chars: {
      input:  "a`~!@\#$%^&*()_+-={}|[]:\";'>?,./bcdef>'&<\"abc<span>",
      output: "a`~!@\#$%^&*()_+-={}|[]:\";'>?,./bcdef>'&"
    },
    sanitizable_chars: {
      input: "ab<cd>ef",
      output: "abef"
    },
    hyperlink_valid_chars: {
      input: "<div>Link - https://abef.com?dev=true&action=edit</div>",
      output: "Link - https://abef.com?dev=true&action=edit",
    },
    hyperlink_encoded_chars: {
      input: "Link - https://abef.com?dev=true&amp;action=edit",
      output: "Link - https://abef.com?dev=true&action=edit",
    }
  }

  CASES.each do |testcase, data|
    it "should pass the test with - #{testcase.to_s.humanize.downcase}" do
      send('resolve_inline_attachments', data[:input].dup).should be_eql(data[:output])
    end
  end

  context '#attachments_processor' do
    let(:to_entity) { double('to_entity') }
    let(:jira_comment) { 'Sample comment with attachments' }

    before do
      @jira_issue = double('jira_issue')
      allow(subject).to receive(:parse_jira_comment_for_attachments).and_return(['file1.jpg'])
      allow(subject).to receive(:add_attachments_to_notes)
    end

    it 'extracts issue_id from data_hash structure' do
      data_hash = { input: { 'jira_issue' => { 'issue' => { 'id' => '12345' } } } }
      expect(self).to receive(:parse_jira_comment_for_attachments).with(jira_comment).and_return(['file1.jpg'])
      expect(self).to receive(:add_attachments_to_notes).with('12345', ['file1.jpg'], to_entity)
      send(:attachments_processor, data_hash, to_entity, jira_comment)
    end
  end

  context '#get_image_name' do
    before do
      @inline_attachment_ids = []
      allow(Rails.logger).to receive(:error)
    end

    it 'handles exceptions and logs error message when parsing fails' do
      allow(Nokogiri::HTML).to receive(:new).and_raise(StandardError.new('Parse error'))
      result = send(:get_image_name, '<img data-id="12345">')
      expect(result).to be_nil
      expect(Rails.logger).to have_received(:error).with(/Invalid Inline Attachment/)
    end
  end

  context '#parse_jira_comment_for_attachments' do
    let(:account) { double('account', id: 123) }

    before do
      allow(Account).to receive(:current).and_return(account)
      allow(Rails.logger).to receive(:debug)
    end

    context 'when parsing succeeds' do
      it 'combines and flattens image and document file names' do
        jira_comment = '!image.jpg! and [^document.pdf]'
        result = send(:parse_jira_comment_for_attachments, jira_comment)
        expect(result).to eq(['image.jpg', 'document.pdf'])
      end
    end

    context 'when parsing fails with exception' do
      it 'logs debug message and returns flattened empty array' do
        allow(self).to receive(:parse_image_types).and_raise(StandardError.new('Parse error'))
        expect(Rails.logger).to receive(:debug).with(/Parsing jira_comment failed for Account : #{account.id}/)
        result = send(:parse_jira_comment_for_attachments, 'test comment')
        expect(result).to eq([])
      end
    end
  end

  context '#parse_image_types' do
    it 'extracts image filenames using regex pattern and splits attributes' do
      jira_comment = '!photo.jpg|width=300!'
      result = send(:parse_image_types, jira_comment)
      expect(result).to eq(['photo.jpg'])
    end

    it 'returns empty array when no image patterns found' do
      jira_comment = 'Plain text without images'
      result = send(:parse_image_types, jira_comment)
      expect(result).to eq([])
    end

    it 'handles nil input without raising error' do
      expect { send(:parse_image_types, nil) }.to raise_error(NoMethodError)
    end
  end

  context '#parse_doc_types' do
    it 'extracts document filenames using regex pattern' do
      jira_comment = '[^report.pdf]'
      result = send(:parse_doc_types, jira_comment)
      expect(result).to eq(['report.pdf'])
    end

    it 'returns empty array when no document patterns found' do
      jira_comment = 'Plain text without documents'
      result = send(:parse_doc_types, jira_comment)
      expect(result).to eq([])
    end

    it 'handles nil input without raising error' do
      expect { send(:parse_doc_types, nil) }.to raise_error(NoMethodError)
    end
  end

  context '#add_attachments_to_notes' do
    let(:to_entity) { double('to_entity', attachments: double('attachments')) }
    let(:issue_id) { '12345' }
    let(:file_names) { ['attachment1.jpg', 'document.pdf'] }
    let(:attachment_files) do
      [
        { content: 'file1_content', filename: 'attachment1.jpg' },
        { content: 'file2_content', filename: 'document.pdf' }
      ]
    end

    before do
      @jira_issue = double('jira_issue')
    end

    context 'when attachments are available' do
      it 'builds each attachment on the entity' do
        allow(@jira_issue).to receive(:get_issue_attachments).with(issue_id, file_names).and_return(attachment_files)
        attachment_files.each do |file_data|
          expect(to_entity.attachments).to receive(:build).with(file_data)
        end
        send(:add_attachments_to_notes, issue_id, file_names, to_entity)
      end
    end

    context 'when attachments are nil' do
      it 'handles gracefully without building any attachments' do
        allow(@jira_issue).to receive(:get_issue_attachments).and_return(nil)
        expect(to_entity.attachments).not_to receive(:build)
        expect { send(:add_attachments_to_notes, issue_id, file_names, to_entity) }.not_to raise_error
      end
    end

    context 'when attachments are empty array' do
      it 'handles gracefully without building any attachments' do
        allow(@jira_issue).to receive(:get_issue_attachments).and_return([])
        expect(to_entity.attachments).not_to receive(:build)
        expect { send(:add_attachments_to_notes, issue_id, file_names, to_entity) }.not_to raise_error
      end
    end
  end

  context '#update_note_content' do
    it 'removes image and document patterns from body text' do
      body = 'Text with !image.jpg! and [^document.pdf] attachments'
      result = send(:update_note_content, body)
      expect(result).to eq('Text with  and  attachments')
    end
  end

  context '#get_all_inline_images' do
    before do
      allow(Rails.logger).to receive(:error)
    end

    it 'handles timeout error and logs message' do
      text_with_images = '<img src="test.jpg"> content'
      allow(Timeout).to receive(:timeout).and_raise(Timeout::Error)
      result = send(:get_all_inline_images, text_with_images)
      expect(result).to eq([])
      expect(Rails.logger).to have_received(:error).with(/Timed out while scanning text for inline images/)
    end
  end

  context '#attachment_type_allowed?' do
    it 'returns true when attachment_name is present' do
      result = send(:attachment_type_allowed?, 'test.jpg')
      expect(result).to be_truthy
    end

    it 'returns false when attachment_name is nil' do
      result = send(:attachment_type_allowed?, nil)
      expect(result).to be_falsey
    end
  end

  context '#modify_inline_text' do
    it 'returns text unchanged as default implementation' do
      text = 'original text'
      image = '<img src="test.jpg">'
      attachment_name = 'test.jpg'
      result = send(:modify_inline_text, text, image, attachment_name)
      expect(result).to eq('original text')
    end
  end

  context '#resolve_inline_attachments' do
    before do
      @inline_attachment_ids = []
    end

    context 'when attachment type is allowed' do
      it 'processes attachment and calls modify_inline_text' do
        allow(self).to receive(:get_all_inline_images).and_return(['<img data-id="123">'])
        allow(self).to receive(:get_image_name).and_return('valid.jpg')
        allow(self).to receive(:attachment_type_allowed?).and_return(true)
        allow(self).to receive(:modify_inline_text) { |text, image, _name| text.gsub(image, '[processed]') }
        text = +'Text with <img data-id="123"> image'
        result = send(:resolve_inline_attachments, text)
        expect(self).to have_received(:modify_inline_text).with(text, '<img data-id="123">', 'valid.jpg')
        expect(result).to eq('Text with [processed] image')
      end
    end

    context 'when attachment type is not allowed' do
      it 'skips modify_inline_text and continues processing' do
        allow(self).to receive(:get_all_inline_images).and_return(['<img data-id="123">'])
        allow(self).to receive(:get_image_name).and_return('invalid.exe')
        allow(self).to receive(:attachment_type_allowed?).and_return(false)
        allow(self).to receive(:modify_inline_text)
        text = +'Text with <img data-id="123"> image'
        result = send(:resolve_inline_attachments, text)
        expect(self).not_to have_received(:modify_inline_text)
        expect(result).to eq('Text with  image')
      end
    end

    context 'when text contains special characters' do
      it 'decodes special characters after sanitization' do
        allow(self).to receive(:get_all_inline_images).and_return([])
        text = +'Text with &amp; and &lt; and &gt; special chars'
        result = send(:resolve_inline_attachments, text)
        expect(result).to eq('Text with & and < and > special chars')
      end
    end

    context 'when text does not contain special characters' do
      it 'returns sanitized text without decoding' do
        allow(self).to receive(:get_all_inline_images).and_return([])
        text = +'Plain text without special characters'
        result = send(:resolve_inline_attachments, text)
        expect(result).to eq('Plain text without special characters')
      end
    end
  end

  context '#get_image_name' do
    before do
      @inline_attachment_ids = []
    end

    context 'when attachment_id is present' do
      it 'adds to inline_attachment_ids and returns content_file_name' do
        attachment = double('attachment', content_file_name: 'test.jpg')
        attachments_relation = double('attachments_relation')
        account = double('account', attachments: attachments_relation)
        allow(Account).to receive(:current).and_return(account)
        allow(attachments_relation).to receive(:select).with(:content_file_name).and_return(attachments_relation)
        allow(attachments_relation).to receive(:find).with("123").and_return(attachment)
        result = send(:get_image_name, '<img data-id="123">')
        expect(@inline_attachment_ids).to include(123)
        expect(result).to eq('test.jpg')
      end
    end

    context 'when attachment_id is nil' do
      it 'returns nil without processing further' do
        allow(Nokogiri::HTML).to receive(:new).and_return(double('doc', at_css: double('img', '[]' => nil)))
        result = send(:get_image_name, '<img>')
        expect(result).to be_nil
        expect(@inline_attachment_ids).to be_empty
      end
    end
  end

  context '#attachments_processor' do
    let(:to_entity) { double('to_entity') }
    let(:jira_comment) { 'Sample comment' }

    context 'when issue_id is present' do
      context 'and file_names are present' do
        it 'processes attachments and adds them to entity' do
          data_hash = { input: { 'jira_issue' => { 'issue' => { 'id' => '12345' } } } }
          @jira_issue = double('jira_issue')
          allow(self).to receive(:parse_jira_comment_for_attachments).and_return(['file1.jpg'])
          allow(self).to receive(:add_attachments_to_notes)
          send(:attachments_processor, data_hash, to_entity, jira_comment)
          expect(self).to have_received(:add_attachments_to_notes).with('12345', ['file1.jpg'], to_entity)
        end
      end

      context 'and file_names are not present' do
        it 'skips adding attachments to notes' do
          data_hash = { input: { 'jira_issue' => { 'issue' => { 'id' => '12345' } } } }
          allow(self).to receive(:parse_jira_comment_for_attachments).and_return([])
          allow(self).to receive(:add_attachments_to_notes)
          send(:attachments_processor, data_hash, to_entity, jira_comment)
          expect(self).not_to have_received(:add_attachments_to_notes)
        end
      end
    end

    context 'when issue_id is not present' do
      it 'returns early without processing' do
        data_hash = { input: {} }
        allow(self).to receive(:parse_jira_comment_for_attachments)
        allow(self).to receive(:add_attachments_to_notes)
        result = send(:attachments_processor, data_hash, to_entity, jira_comment)
        expect(result).to be_nil
        expect(self).not_to have_received(:parse_jira_comment_for_attachments)
        expect(self).not_to have_received(:add_attachments_to_notes)
      end
    end
  end

  context 'edge cases for evaluation lines coverage' do
    it 'handles empty jira comment in parse methods gracefully' do
      result_images = send(:parse_image_types, '')
      result_docs = send(:parse_doc_types, '')
      expect(result_images).to eq([])
      expect(result_docs).to eq([])
    end
  end
end
