# frozen_string_literal: true
require 'spec_helper'
RSpec.describe ServiceBot::Collaboration::Utils do
  setup :activate_authlogic

  MARKDOWN_ARRAY = [{ body: '## Router issue
<FC_USER_NAME:Thomas Fuller> Can you ping the **routers** and give a quick update on the status' }.with_indifferent_access,
                    { body: '<FC_USER_NAME:John Diego> Let me check and get back to you on this. Meanwhile please try accessing this URL [title](https://www.example.com)' }.with_indifferent_access,
                    { body: "<FC_USER_NAME:John Diego> Looks like one of the *central router* is down. I had just reset the router. Router restart completed successfully. Confirming that there is no ~~outage~~ at\n\n1. block B\n2. block C\n3. block D" }.with_indifferent_access,
                    { body: "<FC_USER_NAME:Thomas Fuller> Thank you for the swift response guys. Issue resolved and I'm closing the ticket now with `Routers restarted successfully`" }.with_indifferent_access]

  USER_ENTERED_HTML = [{ body: "<p>This is a <em>formatted</em> message with <strong>HTML</strong> tags</p>" }.with_indifferent_access]

  HTML_ARRAY = [{ body: "<h2>Router issue</h2>\n\n<p><strong style=\"color: #12344D;\">Thomas Fuller</strong> Can you ping the <strong>routers</strong> and give a quick update on the status</p>\n" }.with_indifferent_access,
                { body: "<p><strong style=\"color: #12344D;\">John Diego</strong> Let me check and get back to you on this. Meanwhile please try accessing this URL <a href=\"https://www.example.com\">title</a></p>\n" }.with_indifferent_access,
                { body: "<p><strong style=\"color: #12344D;\">John Diego</strong> Looks like one of the <em>central router</em> is down. I had just reset the router. Router restart completed successfully. Confirming that there is no <del>outage</del> at</p>\n<ol style=\"padding-left: 15px;\"><li>block B</li>\n<li>block C</li>\n<li>block D</li>\n</ol>" }.with_indifferent_access,
                { body: "<p><strong style=\"color: #12344D;\">Thomas Fuller</strong> Thank you for the swift response guys. Issue resolved and I&#39;m closing the ticket now with <code>Routers restarted successfully</code></p>\n" }.with_indifferent_access]

  ESCAPED_HTML_ARRAY = [{ body: "<p>&lt;p&gt;This is a &lt;em&gt;formatted&lt;/em&gt; message with &lt;strong&gt;HTML&lt;/strong&gt; tags&lt;/p&gt;</p>\n" }.with_indifferent_access]

  let(:collaboration_utils_class) do
    Class.new  do
      include ServiceBot::Collaboration::Utils
      define_method :initialize do |tool_value|
        @params = {}
        @params[:tool] = tool_value
      end
    end.new('ms_teams')
  end


  before_all do
    @agent.make_current
  end

  context 'when messages in markdown format are received in array' do
    it 'should transform the markdown to html and return in the same array' do
      result = collaboration_utils_class.transform_messages(MARKDOWN_ARRAY.deep_dup)
      expect(result).to match_array(HTML_ARRAY)
    end

    context 'when messages contain user entered HTML' do
      it 'should escape the HTML' do
        result = collaboration_utils_class.transform_messages(USER_ENTERED_HTML)
        expect(result).to match_array(ESCAPED_HTML_ARRAY)
      end
    end
  end

  context 'when message is received in markdown format' do
    it 'should transform the markdown to text' do
      result = collaboration_utils_class.strip_markdown_from_message_body(MARKDOWN_ARRAY[0].deep_dup)
      expect(result['body']).to eq("Router issue\nThomas Fuller Can you ping the routers and give a quick update on the status\n")
    end
  end
end
