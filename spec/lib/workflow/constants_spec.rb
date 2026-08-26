# frozen_string_literal: true
require 'spec_helper'

RSpec.describe Workflow::Constants do
  describe 'Api V1 Deprecation Regex' do
    context 'has v1 url ' do
      v1_urls = %w[/helpdesk/tickets/[:ticket_id]/conversations/note.json /itil/problem_fields.json /itil/changes/[:change_id]/notes.json /itil/releases/[id]/detach_ci.json /agents/[id].json /itil/requesters.json /itil/departments/[id].json /cmdb/items/[id]/detach_relationship.json /solution/categories/[id]/folders/[id].json /catalog/request_items/[item_display_id]/service_request.json]
      v1_urls.each do |url|
        it 'should return false' do
          expect(Workflow::Constants::V2_API_REGEX.match?(url)).to be_falsey
        end
      end
    end

    context 'dont has v1 url ' do
      v2_urls = %w[api/v2/problems /api/v2/assets/[display_id] /api/v2/agents/[id] /api/v2/releases/[id]/notes]
      v2_urls.each do |url|
        it 'should return true' do
          expect(Workflow::Constants::V2_API_REGEX.match?(url)).to be_truthy
        end
      end
    end

  end
end
