# frozen_string_literal: true

require 'spec_helper'

RSpec.describe DestroyTags, type: :worker do
  include Ticket::TicketsTestHelper
  include WorkspaceHelper
  include SolutionsHelper

  describe 'sidekiq options' do
    it { is_expected.to be_processed_in :destroy_tags }
  end

  describe '#perform' do
    let(:primary_workspace) { Workspace.primary_workspace }
    let(:global_workspace) { Account.current.global_workspace_from_cache }
    let(:tag_name) { Faker::Name.name }
    let(:tag) { @account.tags.create(name: tag_name) }
    let(:ticket) { create_ticket(workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID ) }
    let(:solution_article) { create_solution_article }
    let(:user) { add_new_user(@account) }

    before do
      solution_article
      ticket.update(tags: [tag])
      solution_article.update(tags: [tag])
      user.update(tags: [tag])
    end

    let(:args) do
      {
        workspace_id: workspace_id,
        tag_ids: [tag.id]
      }
    end

    context 'when account is in ITSM mode' do
      context 'when tags are used in a single workspace' do
        let(:workspace_id) { primary_workspace.display_id }

        it 'deletes the tags and tag uses' do
          subject.perform(args)
          expect(primary_workspace.tags.where(id: args[:tag_ids])).to be_empty
          expect(ticket.tags.where(name: tag_name)).to be_empty
          expect(solution_article.tags.where(name: tag_name)).to be_empty
          expect(user.tags.where(name: tag_name)).to be_empty
        end

        it 'clears the tags from cache' do
          expect_any_instance_of(Workspace).to receive(:clear_tags_from_cache)
          subject.perform(args)
        end

        context 'when an exception is raised' do
          before do
            allow_any_instance_of(Helpdesk::Tag).to receive(:destroy).and_raise(StandardError)
          end

          it 'handles the exception' do
            expect(NewRelic::Agent).to receive(:notice_error).with(StandardError)
            subject.perform(args)
          end
        end

        context 'when global workspace is passed' do
          let(:workspace_id) { Workspace::GLOBAL_WORKSPACE_DISPLAY_ID }

          it 'does not delete the tags' do
            subject.perform(args)
            expect(ticket.tags.where(name: tag_name)).not_to be_empty
            expect(solution_article.tags.where(name: tag_name)).not_to be_empty
            expect(user.tags.where(name: tag_name)).not_to be_empty
          end
        end
      end

      context 'when tags are used in multiple workspaces' do
        let!(:it_workspace) { create_workspaces(template_type: Workspace::TEMPLATE_TYPE[:it]) }
        let(:workspace_id) { it_workspace.display_id }

        it 'deletes the tag from user' do
          subject.perform(args)
          expect(ticket.tags.where(name: tag_name)).not_to be_empty
          expect(solution_article.tags.where(name: tag_name)).not_to be_empty
          expect(user.tags.where(name: tag_name)).to be_empty
        end

        context 'when multiple tickets uses the tag' do
          let(:ticket2) { create_ticket(workspace_id: it_workspace.display_id) }
          before do
            ticket2.update(tags: [tag])
          end

          it 'updates the tag uses count' do
            expect { subject.perform(args) }.to change { tag.reload.tag_uses_count }.by(-2)
          end
        end
      end
    end

    context 'when account is in MSP mode', account_mode: :msp do
      context 'when global workspace is passed' do
        let(:workspace_id) { Workspace::GLOBAL_WORKSPACE_DISPLAY_ID }

        context 'when tags are used in a single workspace' do
          # it 'deletes the tags and tag uses' do
          #   subject.perform(args)
          #   expect(account.tags.where(id: args[:tag_ids])).to be_empty
          #   expect(ticket.tags.where(name: tag_name)).to be_empty
          #   expect(solution_article.tags.where(name: tag_name)).to be_empty
          #   expect(user.tags.where(name: tag_name)).to be_empty
          # end

          # it 'clears the tags from cache' do
          #   expect_any_instance_of(Account).to receive(:clear_tags_from_cache)
          #   subject.perform(args)
          # end
        end

        context 'when tags are used in multiple workspaces' do
          let!(:it_workspace) { create_workspaces(template_type: Workspace::TEMPLATE_TYPE[:it]) }

          # it 'deletes the tag and tag uses' do
          #   subject.perform(args)
          #   expect(ticket.tags.where(name: tag_name)).to be_empty
          #   expect(solution_article.tags.where(name: tag_name)).to be_empty
          #   expect(user.tags.where(name: tag_name)).to be_empty
          # end

          context 'when multiple tickets uses the tag' do
            let(:ticket2) { create_ticket(workspace_id: it_workspace.display_id) }
            before do
              ticket2.update(tags: [tag])
            end

            # it 'deletes the tag and tag uses' do
            #   subject.perform(args)
            #   expect(account.tags.where(name: tag_name)).to be_empty
            #   expect(ticket.tags.where(name: tag_name)).to be_empty
            #   expect(ticket2.tags.where(name: tag_name)).to be_empty
            #   expect(solution_article.tags.where(name: tag_name)).to be_empty
            #   expect(user.tags.where(name: tag_name)).to be_empty
            # end
          end
        end
      end

      # context 'when global workspace is not passed' do
      #   let(:workspace_id) { primary_workspace.display_id }
      #
      #   it 'does not delete the tags' do
      #     subject.perform(args)
      #     expect(account.tags.where(name: tag_name)).not_to be_empty
      #     expect(ticket.tags.where(name: tag_name)).not_to be_empty
      #     expect(solution_article.tags.where(name: tag_name)).not_to be_empty
      #     expect(user.tags.where(name: tag_name)).not_to be_empty
      #   end
      # end
    end
  end
end
