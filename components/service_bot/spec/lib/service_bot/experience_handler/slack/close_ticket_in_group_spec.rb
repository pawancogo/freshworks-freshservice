# frozen_string_literal: true

require 'spec_helper'

RSpec.describe ServiceBot::ExperienceHandler::Slack::CloseTicketInGroup, type: :unit do
  include TicketHelper

  let(:ticket) { create_ticket(status: Ticket::TicketField::TicketStatus::OPEN, requester_id: @agent.id) }
  let(:closed_ticket) { create_ticket(status: Ticket::TicketField::TicketStatus::CLOSED, requester_id: @agent.id) }
  let(:other_user) { add_test_agent(Account.current) }
  let(:other_user_ticket) { create_ticket(status: Ticket::TicketField::TicketStatus::OPEN, requester_id: other_user.id) }

  before do
    @agent.make_current
    allow(SlackBlockKitBuilder).to receive(:new) do |args|
      double('SlackBlockKitBuilder', render: {
        blocks: [{
          text: {
            text: args[:params][:message] || 'mocked message'
          }
        }]
      })
    end
  end

  def params(ticket_id:, options: {})
    {
      "app_users" => [{
        "profile" => {
          "profile_unique_id" => @agent.email,
          "external_user_id" => "U029VB1PUSF"
        }
      }],
      "client" => {
        "channel_unique_id" => "T029NCQJDAA",
        "account_id" => Account.current.id
      },
      "action_block" => {
        "payload" => {
          "actions" => [{
            "value" => {
              ticket_id: ticket_id,
              parent_thread_id: '1633336726.000800',
              channel_unique_id: 'T029NCQJDAA',
              group_id: 7839866231326592759
            }.merge(options).to_json
          }]
        }
      },
      "user_email" => @agent.email
    }.with_indifferent_access
  end

  describe '#call' do
    context 'when can_close_ticket? returns false' do
      context 'when User.current is nil' do
        before { User.reset_current_user }

        it 'shows access denied message' do
          result = described_class.new(params: params(ticket_id: ticket.display_id)).call

          expect(result[:type]).to eq('VIEW_UPDATE')
          expect(result.dig(:view, :blocks)&.last&.dig(:text, :text)).to include(I18n.t('answer_bot.templates.ticket_update_access_denied'))
        end
      end

      context 'when ticket is not found' do
        it 'shows access denied message' do
          result = described_class.new(params: params(ticket_id: 999999)).call

          expect(result[:type]).to eq('VIEW_UPDATE')
          expect(result.dig(:view, :blocks)&.last&.dig(:text, :text)).to include(I18n.t('answer_bot.templates.ticket_update_access_denied'))
        end
      end

      context 'when user is not ticket requester and not an agent' do
        let(:customer) { add_new_user(Account.current) }

        before { customer.make_current }

        it 'shows access denied message' do
          result = described_class.new(params: params(ticket_id: other_user_ticket.display_id)).call

          expect(result[:type]).to eq('VIEW_UPDATE')
          expect(result.dig(:view, :blocks)&.last&.dig(:text, :text)).to include(I18n.t('answer_bot.templates.ticket_update_access_denied'))
        end
      end

      context 'when agent does not have ticket permission' do
        it 'shows access denied message' do
          # Force creation of other_user_ticket before stubbing
          ticket_to_close = other_user_ticket
          @agent.make_current
          allow(User.current).to receive(:agent?).and_return(true)
          allow(User.current).to receive(:has_ticket_permission?).and_return(false)

          result = described_class.new(params: params(ticket_id: ticket_to_close.display_id)).call

          expect(result[:type]).to eq('VIEW_UPDATE')
          expect(result.dig(:view, :blocks)&.last&.dig(:text, :text)).to include(I18n.t('answer_bot.templates.ticket_update_access_denied'))
        end
      end

      context 'when agent does not have edit_ticket_properties privilege' do
        it 'shows access denied message' do
          # Force creation of other_user_ticket before stubbing
          ticket_to_close = other_user_ticket
          @agent.make_current
          allow(User.current).to receive(:agent?).and_return(true)
          allow(User.current).to receive(:has_ticket_permission?).and_return(true)
          allow(User.current).to receive(:privilege?).with(:edit_ticket_properties).and_return(false)

          result = described_class.new(params: params(ticket_id: ticket_to_close.display_id)).call

          expect(result[:type]).to eq('VIEW_UPDATE')
          expect(result.dig(:view, :blocks)&.last&.dig(:text, :text)).to include(I18n.t('answer_bot.templates.ticket_update_access_denied'))
        end
      end
    end

    context 'when user is ticket requester' do
      it 'allows closing the ticket' do
        allow(ServiceBot::Services::SaveResolutionNotes).to receive(:new).and_return(double(call: nil))
        allow(ServiceBot::Actions::PostMessage).to receive(:new).and_return(double(call: nil))
        allow(ServiceBot::ExperienceHandler::Slack::SlackEmojiHelper).to receive(:new).and_return(double(call: nil))

        result = described_class.new(params: params(ticket_id: ticket.display_id)).call

        expect(result[:type]).to eq('VIEW_UPDATE')
        expect(result.dig(:view, :blocks)&.last&.dig(:text, :text)).to include(I18n.t('answer_bot.slack.ticket_successfully_closed'))
      end
    end

    context 'when agent has proper permissions' do
      it 'allows closing ticket owned by another user' do
        # Force creation of other_user_ticket before stubbing
        ticket_to_close = other_user_ticket
        @agent.make_current
        allow(User.current).to receive(:agent?).and_return(true)
        allow(User.current).to receive(:has_ticket_permission?).and_return(true)
        allow(User.current).to receive(:privilege?).and_return(true)
        allow(ServiceBot::Services::SaveResolutionNotes).to receive(:new).and_return(double(call: nil))
        allow(ServiceBot::Actions::PostMessage).to receive(:new).and_return(double(call: nil))
        allow(ServiceBot::ExperienceHandler::Slack::SlackEmojiHelper).to receive(:new).and_return(double(call: nil))

        result = described_class.new(params: params(ticket_id: ticket_to_close.display_id)).call

        expect(result[:type]).to eq('VIEW_UPDATE')
        expect(result.dig(:view, :blocks)&.last&.dig(:text, :text)).to include(I18n.t('answer_bot.slack.ticket_successfully_closed'))
      end
    end

    context 'when ticket is already closed' do
      it 'shows ticket already closed message' do
        result = described_class.new(params: params(ticket_id: closed_ticket.display_id)).call

        expect(result[:type]).to eq('VIEW_UPDATE')
        expect(result.dig(:view, :blocks)&.last&.dig(:text, :text)).to include(I18n.t('answer_bot.slack.ticket_already_closed'))
      end
    end

    context 'when ticket is resolved' do
      let(:resolved_ticket) { create_ticket(status: Ticket::TicketField::TicketStatus::RESOLVED, requester_id: @agent.id) }

      it 'shows ticket already closed message' do
        result = described_class.new(params: params(ticket_id: resolved_ticket.display_id)).call

        expect(result[:type]).to eq('VIEW_UPDATE')
        expect(result.dig(:view, :blocks)&.last&.dig(:text, :text)).to include(I18n.t('answer_bot.slack.ticket_already_closed'))
      end
    end

    context 'when ticket close fails' do
      it 'shows ticket close failed message' do
        allow(ServiceBot::Services::SaveResolutionNotes).to receive(:new).and_return(double(call: nil))
        allow(Account.current.tickets).to receive(:find_by).with(display_id: ticket.display_id).and_return(ticket)
        allow(ticket).to receive(:update!).and_raise(StandardError.new('Database error'))

        result = described_class.new(params: params(ticket_id: ticket.display_id)).call

        expect(result[:type]).to eq('VIEW_UPDATE')
        expect(result.dig(:view, :blocks)&.last&.dig(:text, :text)).to include(I18n.t('answer_bot.slack.ticket_close_failed'))
      end
    end

    context 'when ticket is successfully closed' do
      let(:post_message_double) { double('PostMessage', call: nil) }
      let(:emoji_helper_double) { double('EmojiHelper', call: nil) }
      let(:save_resolution_notes_double) { double('SaveResolutionNotes', call: nil) }

      before do
        allow(ServiceBot::Actions::PostMessage).to receive(:new).and_return(post_message_double)
        allow(ServiceBot::ExperienceHandler::Slack::SlackEmojiHelper).to receive(:new).and_return(emoji_helper_double)
        allow(ServiceBot::Services::SaveResolutionNotes).to receive(:new).and_return(save_resolution_notes_double)
      end

      it 'closes the ticket' do
        described_class.new(params: params(ticket_id: ticket.display_id)).call
        expect(ticket.reload.status).to eq(Ticket::TicketField::TicketStatus::CLOSED)
      end

      it 'calls SaveResolutionNotes service' do
        expect(ServiceBot::Services::SaveResolutionNotes).to receive(:new).with(ticket).and_return(save_resolution_notes_double)
        expect(save_resolution_notes_double).to receive(:call)

        described_class.new(params: params(ticket_id: ticket.display_id)).call
      end

      it 'adds checkmark emoji to thread' do
        test_params = params(ticket_id: ticket.display_id)
        expect(ServiceBot::ExperienceHandler::Slack::SlackEmojiHelper).to receive(:new)
          .with(params: test_params, emoji_name: 'white_check_mark')
          .and_return(emoji_helper_double)

        described_class.new(params: test_params).call
      end

      it 'posts closure message to channel' do
        expect(post_message_double).to receive(:call)
        described_class.new(params: params(ticket_id: ticket.display_id)).call
      end

      it 'shows success confirmation message' do
        result = described_class.new(params: params(ticket_id: ticket.display_id)).call

        expect(result[:type]).to eq('VIEW_UPDATE')
        expect(result.dig(:view, :blocks)&.last&.dig(:text, :text)).to include(I18n.t('answer_bot.slack.ticket_successfully_closed'))
      end

      context 'when article context is present' do
        it 'sends feedback to Freddy' do
          feedback_double = double('Feedback', call: nil)
          allow(ServiceBot::Freddy::Feedback).to receive(:new).and_return(feedback_double)

          expect(ServiceBot::Freddy::Feedback).to receive(:new).with(
            trace_id: 'test-trace-id',
            params: {
              event_source: ServiceBot::EVENT_SOURCE[:slack],
              is_helpful: true,
              conversation_id: 'test-conversation-id'
            },
            property: :solution_suggestions_feedback
          )

          described_class.new(params: params(
            ticket_id: ticket.display_id,
            options: {
              article_context: true,
              trace_id: 'test-trace-id',
              conversation_id: 'test-conversation-id'
            }
          )).call
        end

        it 'does not send feedback when trace_id is missing' do
          expect(ServiceBot::Freddy::Feedback).not_to receive(:new)

          described_class.new(params: params(
            ticket_id: ticket.display_id,
            options: { article_context: true, conversation_id: 'test-conversation-id' }
          )).call
        end

        it 'does not send feedback when conversation_id is missing' do
          expect(ServiceBot::Freddy::Feedback).not_to receive(:new)

          described_class.new(params: params(
            ticket_id: ticket.display_id,
            options: { article_context: true, trace_id: 'test-trace-id' }
          )).call
        end
      end

      context 'when emoji helper raises error' do
        it 'logs error and continues' do
          allow(ServiceBot::ExperienceHandler::Slack::SlackEmojiHelper).to receive(:new)
            .and_raise(StandardError.new('Emoji error'))
          allow(Rails.logger).to receive(:error)

          expect(Rails.logger).to receive(:error).with(/Failed to add checkmark emoji/)
          result = described_class.new(params: params(ticket_id: ticket.display_id)).call
          expect(result).to be_present
        end
      end

      context 'workspace_id and channel_group_id fallback paths' do
        it 'uses string key for workspace_id when symbol key is not present' do
          custom_params = params(ticket_id: ticket.display_id, options: { channel_unique_id: nil })
          custom_params[:client].delete(:channel_unique_id)
          custom_params[:client]['channel_unique_id'] = 'T123456789'

          expect(ServiceBot::Actions::PostMessage).to receive(:new) do |args|
            expect(args[:payload][:realm_workspace_id]).to eq('T123456789')
            post_message_double
          end

          described_class.new(params: custom_params).call
        end

        it 'uses params[:group_id] as fallback for channel_group_id' do
          custom_params = params(ticket_id: ticket.display_id, options: { group_id: nil })
          custom_params[:group_id] = 'custom_group_id'

          expect(ServiceBot::Actions::PostMessage).to receive(:new) do |args|
            expect(args[:payload][:group_id]).to eq('custom_group_id')
            post_message_double
          end

          described_class.new(params: custom_params).call
        end

        it 'uses params.dig(:client, :group_id) as fallback for channel_group_id' do
          custom_params = params(ticket_id: ticket.display_id, options: { group_id: nil })
          custom_params.delete(:group_id)
          custom_params[:client][:group_id] = 'client_group_id'

          expect(ServiceBot::Actions::PostMessage).to receive(:new) do |args|
            expect(args[:payload][:group_id]).to eq('client_group_id')
            post_message_double
          end

          described_class.new(params: custom_params).call
        end

        it 'uses channel_id as fallback for channel_group_id when other sources are nil' do
          custom_params = params(ticket_id: ticket.display_id, options: { group_id: nil })
          custom_params.delete(:group_id)
          custom_params[:client].delete(:group_id)
          custom_params[:client][:channel_id] = 12345

          expect(ServiceBot::Actions::PostMessage).to receive(:new) do |args|
            expect(args[:payload][:group_id]).to eq('12345')
            post_message_double
          end

          described_class.new(params: custom_params).call
        end
      end
    end
  end
end
