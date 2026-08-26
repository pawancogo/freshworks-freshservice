# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Helpdesk::TicketNotifier, type: :mailer do
  include TicketHelper

  let(:test_ticket) { create_ticket(cc_emails: ['andrea@freshservice.com']) }

  describe 'xss sanitization in csat survey processing' do
    before(:each) do
      allow_any_instance_of(Account).to(receive(:csat_survey_serv?).and_return(true))
    end

    let(:malicious_html_encoded) do
      '&lt;a href=&gt;Download Here&lt;/a&gt; fra &lt;a href=&quot;//14.rs&quot;&gt; click &lt;/a&gt; &lt;style&gt;h1 {color:red;}&lt;/style&gt;&lt;h1&gt;HTML injection &lt;/h1&gt;'
    end

    describe '.remove_csat_survey_block' do
      it 'raises for nil and empty string' do
        expect { ::Csat::SurveyTrigger.remove_csat_survey_block(nil) }.to raise_error(NoMethodError)
        expect { ::Csat::SurveyTrigger.remove_csat_survey_block('') }.to raise_error(NoMethodError)
      end

      it 'does not decode any encoded user content' do
        content = "<div>Safe content #{malicious_html_encoded}</div>"
        result = ::Csat::SurveyTrigger.remove_csat_survey_block(content)
        expect(result).to include('&lt;a href=&gt;Download Here&lt;/a&gt;')
        expect(result).to include('&lt;a href="//14.rs"&gt; click &lt;/a&gt;')
        expect(result).to include('&lt;style&gt;h1 {color:red;}&lt;/style&gt;')
        expect(result).to include('&lt;h1&gt;HTML injection &lt;/h1&gt;')
        expect(result).not_to include('<a href="">Download Here</a>')
        expect(result).not_to include('<a href="//14.rs">')
        expect(result).not_to include('<h1>HTML injection')
      end

      it 'removes csat survey block children only from quoted content' do
        csat_block = '<div class="freshdesk_quote"><div class="freshdesk_satisfaction_survey csat_survey"><a href="/survey/fill_survey?">Survey</a></div></div>'
        content = "<div>Safe content</div>#{csat_block}"
        result = ::Csat::SurveyTrigger.remove_csat_survey_block(content)
        parsed_result = Nokogiri::HTML(result)
        quoted_survey_block = parsed_result.at_css('.freshdesk_quote div.freshdesk_satisfaction_survey.csat_survey')

        expect(result).to include('Safe content')
        expect(quoted_survey_block).not_to be_nil
        expect(quoted_survey_block.text.strip).to eq('')
      end

      it 'preserves non-quoted csat blocks unchanged' do
        content = '<div class="freshdesk_satisfaction_survey csat_survey"><a href="/survey/fill_survey?">Survey</a></div>'
        result = ::Csat::SurveyTrigger.remove_csat_survey_block(content)
        parsed_result = Nokogiri::HTML(result)
        non_quoted_survey_block = parsed_result.at_css('div.freshdesk_satisfaction_survey.csat_survey')

        expect(non_quoted_survey_block).not_to be_nil
        expect(non_quoted_survey_block.text).to include('Survey')
      end

      it 'removes children for multiple quoted csat blocks' do
        quoted_one = '<div class="freshdesk_quote"><div class="freshdesk_satisfaction_survey csat_survey"><span>Survey A</span></div></div>'
        quoted_two = '<div class="freshdesk_quote"><div class="csat_survey freshdesk_satisfaction_survey"><span>Survey B</span></div></div>'
        result = ::Csat::SurveyTrigger.remove_csat_survey_block("#{quoted_one}#{quoted_two}")
        parsed_result = Nokogiri::HTML(result)
        quoted_survey_blocks = parsed_result.css('.freshdesk_quote div.freshdesk_satisfaction_survey.csat_survey')

        expect(quoted_survey_blocks.size).to eq(2)
        expect(quoted_survey_blocks.map { |block| block.text.strip }).to all(eq(''))
      end
    end

    describe '.get_survey_embed_content' do
      it 'raises for nil and empty string' do
        expect { ::Csat::SurveyTrigger.get_survey_embed_content(nil, '<a>embed</a>') }.to raise_error(NoMethodError)
        expect { ::Csat::SurveyTrigger.get_survey_embed_content('', '<a>embed</a>') }.to raise_error(NoMethodError)
      end

      it 'replaces csat div inner content with embed code' do
        content = "<div class=\"freshdesk_satisfaction_survey csat_survey\"><a href=\"/survey/fill_survey?\"></a></div> #{malicious_html_encoded}"
        embed_code = '<a href="/survey/fill_survey?token=abc"></a>'
        result = ::Csat::SurveyTrigger.get_survey_embed_content(content, embed_code)
        parsed_result = Nokogiri::HTML(result)
        survey_block = parsed_result.at_css('div.freshdesk_satisfaction_survey.csat_survey')

        expect(result).to include('/survey/fill_survey?token=abc')
        expect(survey_block).not_to be_nil
        expect(survey_block.at_css('a')&.[]('href')).to eq('/survey/fill_survey?token=abc')
        expect(result).to include('&lt;a href=&gt;Download Here&lt;/a&gt;')
        expect(result).to include('&lt;a href="//14.rs"&gt; click &lt;/a&gt;')
      end

      it 'replaces multiple csat blocks regardless of class order' do
        content = '<div class="freshdesk_satisfaction_survey csat_survey"><span>Old A</span></div>'\
                  '<div class="csat_survey freshdesk_satisfaction_survey"><span>Old B</span></div>'
        embed_code = '<a href="/survey/fill_survey?token=xyz"></a>'
        result = ::Csat::SurveyTrigger.get_survey_embed_content(content, embed_code)
        parsed_result = Nokogiri::HTML(result)
        survey_blocks = parsed_result.css('div.freshdesk_satisfaction_survey.csat_survey')

        expect(survey_blocks.size).to eq(2)
        expect(survey_blocks.map { |block| block.at_css('a')&.[]('href') }).to all(eq('/survey/fill_survey?token=xyz'))
        expect(result).not_to include('Old A')
        expect(result).not_to include('Old B')
      end

      it 'keeps non-csat content unchanged' do
        content = '<div class="other_block"><span>Keep me</span></div>'
        result = ::Csat::SurveyTrigger.get_survey_embed_content(content, '<a href="/survey/fill_survey?token=abc"></a>')
        expect(result).to include('Keep me')
        expect(result).to include('other_block')
      end
    end

    it 'email_notification should not decode encoded entities in body when csat_survey_serv is enabled' do
      malicious_body = "<p>Ticket body #{malicious_html_encoded}</p>"
      email = described_class.new.email_notification({
        ticket: test_ticket,
        to: Faker::Internet.email,
        email_body_plain: 'plain text',
        email_body_html: malicious_body,
        subject: Faker::Name.name
      })
      encoded_body = email.body.encoded
      expect(encoded_body).to include('Ticket body')
      expect(encoded_body).not_to include('<a href="">Download Here</a>')
      expect(encoded_body).not_to include('<a href="//14.rs">')
      expect(encoded_body).not_to include('<h1>HTML injection')
    end
  end
end
