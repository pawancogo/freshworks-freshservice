# frozen_string_literal: true
require 'spec_helper'
RSpec.describe ServiceBot::ExperienceHandler::Slack::OpenRequestedItemsModal do
  include TicketHelper
  include Catalog::ItemHelper
  before do
    @ticket ||= create_ticket({ requester_id: @agent.id, responder_id: @agent.id })
  end

  let(:obj) { described_class }

  def build_template(value)
    {"type" => "modal", "title" => {"type" => "plain_text", "text" => I18n.t('answer_bot.slack.requested_items'), "emoji" => true}, "close" => {"type" => "plain_text", "text" => I18n.t("portal.ok"), "emoji" => true}, "blocks" => [{"type" => "divider"}, {"type" => "section", "text" => {"type" => "mrkdwn", "text" => value[0][:name]}}, {"type" => "section", "fields" => [{"type" => "mrkdwn", "text" => "*#{I18n.t("answer_bot.templates.quantity")}*: #{value[0][:quantity]}"}, {"type" => "mrkdwn", "text" => "*#{I18n.t("portal.tickets.sr.cost")}*: #{value[0][:price]}"}]}, {"type" => "divider"}, {"type" => "section", "text" => {"type" => "mrkdwn", "text" => "#{value[1][:name]}"}}, {"type" => "section", "fields" => [{"type" => "mrkdwn", "text" => "*#{I18n.t("answer_bot.templates.quantity")}*: #{value[1][:quantity]}"}, {"type" => "mrkdwn", "text" => "*#{I18n.t("portal.tickets.sr.cost")}*: #{value[1][:price]}"}]}]}
  end

  def build_template_with_more_requested_items(ticket)
    {"type" => "modal", "title" => {"type" => "plain_text", "text" => "Requested Items", "emoji" => true}, "close" => {"type" => "plain_text", "text" => "OK", "emoji" => true}, "blocks" => [{"type" => "divider"}, {"type" => "section", "text" => {"type" => "mrkdwn", "text" => "ℹ️  Maximum of 20 items can be displayed, click view all items to see a complete list"}, "accessory" => {"type" => "button", "text" => {"type" => "plain_text", "text" => "View all items ↗️", "emoji" => true}, "url" => "https://localhost.freshgenie.com/support/tickets/#{ticket.display_id}#requested_items", "action_id" => "button-action"}}, {"type" => "divider"}, {"type" => "section", "text" => {"type" => "mrkdwn", "text" => "Design Software Kit"}}, {"type" => "section", "fields" => [{"type" => "mrkdwn", "text" => "*Quantity*: --"}, {"type" => "mrkdwn", "text" => "*Cost*: --"}]}, {"type" => "divider"}, {"type" => "section", "text" => {"type" => "mrkdwn", "text" => "Design Software Kit"}}, {"type" => "section", "fields" => [{"type" => "mrkdwn", "text" => "*Quantity*: --"}, {"type" => "mrkdwn", "text" => "*Cost*: --"}]}, {"type" => "divider"}, {"type" => "section", "text" => {"type" => "mrkdwn", "text" => "Design Software Kit"}}, {"type" => "section", "fields" => [{"type" => "mrkdwn", "text" => "*Quantity*: --"}, {"type" => "mrkdwn", "text" => "*Cost*: --"}]}, {"type" => "divider"}, {"type" => "section", "text" => {"type" => "mrkdwn", "text" => "Design Software Kit"}}, {"type" => "section", "fields" => [{"type" => "mrkdwn", "text" => "*Quantity*: --"}, {"type" => "mrkdwn", "text" => "*Cost*: --"}]}, {"type" => "divider"}, {"type" => "section", "text" => {"type" => "mrkdwn", "text" => "Design Software Kit"}}, {"type" => "section", "fields" => [{"type" => "mrkdwn", "text" => "*Quantity*: --"}, {"type" => "mrkdwn", "text" => "*Cost*: --"}]}, {"type" => "divider"}, {"type" => "section", "text" => {"type" => "mrkdwn", "text" => "Design Software Kit"}}, {"type" => "section", "fields" => [{"type" => "mrkdwn", "text" => "*Quantity*: --"}, {"type" => "mrkdwn", "text" => "*Cost*: --"}]}, {"type" => "divider"}, {"type" => "section", "text" => {"type" => "mrkdwn", "text" => "Design Software Kit"}}, {"type" => "section", "fields" => [{"type" => "mrkdwn", "text" => "*Quantity*: --"}, {"type" => "mrkdwn", "text" => "*Cost*: --"}]}, {"type" => "divider"}, {"type" => "section", "text" => {"type" => "mrkdwn", "text" => "Design Software Kit"}}, {"type" => "section", "fields" => [{"type" => "mrkdwn", "text" => "*Quantity*: --"}, {"type" => "mrkdwn", "text" => "*Cost*: --"}]}, {"type" => "divider"}, {"type" => "section", "text" => {"type" => "mrkdwn", "text" => "Design Software Kit"}}, {"type" => "section", "fields" => [{"type" => "mrkdwn", "text" => "*Quantity*: --"}, {"type" => "mrkdwn", "text" => "*Cost*: --"}]}, {"type" => "divider"}, {"type" => "section", "text" => {"type" => "mrkdwn", "text" => "Design Software Kit"}}, {"type" => "section", "fields" => [{"type" => "mrkdwn", "text" => "*Quantity*: --"}, {"type" => "mrkdwn", "text" => "*Cost*: --"}]}, {"type" => "divider"}, {"type" => "section", "text" => {"type" => "mrkdwn", "text" => "Design Software Kit"}}, {"type" => "section", "fields" => [{"type" => "mrkdwn", "text" => "*Quantity*: --"}, {"type" => "mrkdwn", "text" => "*Cost*: --"}]}, {"type" => "divider"}, {"type" => "section", "text" => {"type" => "mrkdwn", "text" => "Design Software Kit"}}, {"type" => "section", "fields" => [{"type" => "mrkdwn", "text" => "*Quantity*: --"}, {"type" => "mrkdwn", "text" => "*Cost*: --"}]}, {"type" => "divider"}, {"type" => "section", "text" => {"type" => "mrkdwn", "text" => "Design Software Kit"}}, {"type" => "section", "fields" => [{"type" => "mrkdwn", "text" => "*Quantity*: --"}, {"type" => "mrkdwn", "text" => "*Cost*: --"}]}, {"type" => "divider"}, {"type" => "section", "text" => {"type" => "mrkdwn", "text" => "Design Software Kit"}}, {"type" => "section", "fields" => [{"type" => "mrkdwn", "text" => "*Quantity*: --"}, {"type" => "mrkdwn", "text" => "*Cost*: --"}]}, {"type" => "divider"}, {"type" => "section", "text" => {"type" => "mrkdwn", "text" => "Design Software Kit"}}, {"type" => "section", "fields" => [{"type" => "mrkdwn", "text" => "*Quantity*: --"}, {"type" => "mrkdwn", "text" => "*Cost*: --"}]}, {"type" => "divider"}, {"type" => "section", "text" => {"type" => "mrkdwn", "text" => "Design Software Kit"}}, {"type" => "section", "fields" => [{"type" => "mrkdwn", "text" => "*Quantity*: --"}, {"type" => "mrkdwn", "text" => "*Cost*: --"}]}, {"type" => "divider"}, {"type" => "section", "text" => {"type" => "mrkdwn", "text" => "Design Software Kit"}}, {"type" => "section", "fields" => [{"type" => "mrkdwn", "text" => "*Quantity*: --"}, {"type" => "mrkdwn", "text" => "*Cost*: --"}]}, {"type" => "divider"}, {"type" => "section", "text" => {"type" => "mrkdwn", "text" => "Design Software Kit"}}, {"type" => "section", "fields" => [{"type" => "mrkdwn", "text" => "*Quantity*: --"}, {"type" => "mrkdwn", "text" => "*Cost*: --"}]}, {"type" => "divider"}, {"type" => "section", "text" => {"type" => "mrkdwn", "text" => "Design Software Kit"}}, {"type" => "section", "fields" => [{"type" => "mrkdwn", "text" => "*Quantity*: --"}, {"type" => "mrkdwn", "text" => "*Cost*: --"}]}, {"type" => "divider"}, {"type" => "section", "text" => {"type" => "mrkdwn", "text" => "Design Software Kit"}}, {"type" => "section", "fields" => [{"type" => "mrkdwn", "text" => "*Quantity*: --"}, {"type" => "mrkdwn", "text" => "*Cost*: --"}]}]}
  end

  def error_view
    {"type" => "modal", "title" => {"type" => "plain_text", "text" => I18n.t('answer_bot.slack.requested_items'), "emoji" => true}, "close" => {"type" => "plain_text", "text" => "Close", "emoji" => true}, "blocks" => [{"type" => "section", "text" => {"type" => "mrkdwn", "text" => I18n.t('itil.tabs.no_requested_items')}}]}
  end

  def params
    {
      action_block:{
        payload:{
          actions:[
            {value:"{\"ticket_id\":#{@ticket[:display_id]}"}
          ]
        }
      }
    }
  end

  def requested_item_payload
    {requested_items: [{name: "Design Software Kit", quantity: '--', price: "--"}, {name: "Adobe Photoshop CS6", quantity: '--', price: "--"}]}
  end

  context 'when ticket is valid and has more requested items' do
    it 'should generate requested modal template' do
      ticket_requested_items = obj.new(params:params )
      category = create_service_category
      item = create_service_item( category.id, name: "Design Software Kit")
      for _ in 1..21 do
        create_catalog_requested_item(@ticket.id, item.id, 1)
      end
      ticket_requested_items_template = ticket_requested_items.call[:view]
      expect(ticket_requested_items_template).to eq(build_template_with_more_requested_items(@ticket))
    end
  end

  context 'when ticket is valid and has no requested items' do
    it 'should generate error view template' do
      ticket_requested_items = obj.new(params:params )
      ticket_requested_items_template = ticket_requested_items.call[:view]
      expect(ticket_requested_items_template).to eq(error_view)
    end
  end

  context 'when ticket is invalid' do
    it 'should be nil' do
      ticket_requested_items = obj.new(params: { })
      ticket_requested_items.call.should be_nil
    end
  end
end
