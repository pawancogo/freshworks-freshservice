# frozen_string_literal: true

require 'spec_helper'
RSpec.describe Portal::CheckSpam do

  before { @agent.make_current }
  describe '#errors' do

    context 'when portal_designer is enabled' do
      context 'when admin try to update portal head with spam content' do
        it 'returns update failed error message' do
          @agent.make_current
          params = { content: {template: {head: "<meta http-equiv='refresh' content='5; url:https;//freshworks.com'>"}, pages: {} } }
          expect(Portal::CheckSpam.new(params: params).errors).to match(I18n.t('flash.portal.update.restrict_spam'))
        end
      end

      context 'when admin try to update portal footer with spam content' do
        it 'returns update failed error message' do
          @agent.make_current
          params = { content: {template: {footer: "<script>alert('dummy')</script>"}, pages: {} } }
          expect(Portal::CheckSpam.new(params: params).errors).to match(I18n.t('flash.portal.update.restrict_spam'))
        end
      end

      context 'when admin try to update portal header with spam content' do
        it 'returns update failed error message' do
          @agent.make_current
          params = { content: {template: {header: "<meta http-equiv='location' content='5; url:https;//freshworks.com'>"}, pages: {} } }
          expect(Portal::CheckSpam.new(params: params).errors).to match(I18n.t('flash.portal.update.restrict_spam'))
        end
      end

      context 'when admin try to update portal layout with spam content' do
        it 'returns update failed error message' do
          @agent.make_current
          params = { content: {template: {head: "<script>alert('dummy')</script>"}, pages: {} } }
          expect(Portal::CheckSpam.new(params: params).errors).to match(I18n.t('flash.portal.update.restrict_spam'))
        end
      end

      context 'when admin try to update portal pages with spam content' do
        it 'returns update failed error message' do
          @agent.make_current
          params = { content: {template: {}, pages: {portal_home: "<script>alert('dummy')</script>"} } }
          expect(Portal::CheckSpam.new(params: params).errors).to match(I18n.t('flash.portal.update.restrict_spam'))
        end
      end

      context 'when admin try to update portal' do
        it 'returns false' do
          @agent.make_current
          params = { content: {template: {head: '<h1>Welcome</h1>' }, pages: {} } }
          expect(Portal::CheckSpam.new(params: params).errors).to be false
        end
      end
    end

    context 'when portal_designer is not enabled' do
      context 'when admin try to update portal head with spam content' do
        it 'returns update failed error message' do
          @agent.make_current
          params = { portal_template: {head: "<meta http-equiv='refresh' content='5; url:https;//freshworks.com'>"} }
          expect(Portal::CheckSpam.new(params: params).errors).to match(I18n.t('flash.portal.update.restrict_spam'))
        end
      end

      context 'when admin try to update portal footer with spam content' do
        it 'returns update failed error message' do
          @agent.make_current
          params = { portal_template: {head: "<script>alert('dummy')</script>"} }
          expect(Portal::CheckSpam.new(params: params).errors).to match(I18n.t('flash.portal.update.restrict_spam'))
        end
      end

      context 'when admin try to update portal header with spam content' do
        it 'returns update failed error message' do
          @agent.make_current
          params = { portal_template: {header: "<meta http-equiv='location' content='5; url:https;//freshworks.com'>"} }
          expect(Portal::CheckSpam.new(params: params).errors).to match(I18n.t('flash.portal.update.restrict_spam'))
        end
      end

      context 'when admin try to update portal layout with spam content' do
        it 'returns update failed error message' do
          @agent.make_current
          params = { portal_template: {head: "<script>alert('dummy')</script>"} }
          expect(Portal::CheckSpam.new(params: params).errors).to match(I18n.t('flash.portal.update.restrict_spam'))
        end
      end

      context 'when admin try to update portal pages with spam content' do
        it 'returns update failed error message' do
          @agent.make_current
          params = { portal_page: { content: "<script>alert('dummy')</script>" } }
          expect(Portal::CheckSpam.new(params: params).errors).to match(I18n.t('flash.portal.update.restrict_spam'))
        end
      end

      context 'when admin try to update portal' do
        it 'returns false' do
          @agent.make_current
          params = { portal_page: { content: '<h1>Welcome</h1>' } }
          expect(Portal::CheckSpam.new(params: params).errors).to be false
        end
      end
    end

    context 'when admin is an unverified user' do
      it 'return unverified_user error message' do
        begin
          make_user_unverified
          params = { content: { template: {head: '<h1>Welcome</h1>' }, pages: {} } }
          expect(Portal::CheckSpam.new(params: params).errors).to match(I18n.t('flash.general.unverified_user'))
        ensure
          make_user_verified
        end
      end
    end

    context 'when admin update portal pages with spam in sandbox account' do
      context 'when production account is whitelisted' do
        it 'returns false' do
          @agent.make_current
          params = { portal_page: { content: "<script>alert('dummy')</script>" } }
          stub_sandbox_account
          stub_prod_account
          stub_portal_scripting_whitelisted
          expect(Portal::CheckSpam.new(params: params).errors).to be false
          unstub_sandbox_account
          unstub_prod_account
          unstub_portal_scripting_whitelisted
        end
      end

      context 'when production account is not whitelisted' do
        it 'returns update failed error message' do
          @agent.make_current
          params = { portal_page: { content: "<script>alert('dummy')</script>" } }
          stub_sandbox_account
          stub_prod_account
          unstub_portal_scripting_whitelisted
          expect(Portal::CheckSpam.new(params: params).errors).to match(I18n.t('flash.portal.update.restrict_spam'))
          unstub_sandbox_account
          unstub_prod_account
        end
      end

      context 'when production account is nil' do
        it 'returns update failed error message' do
          @agent.make_current
          params = { portal_page: { content: "<script>alert('dummy')</script>" } }
          stub_sandbox_account
          unstub_prod_account
          unstub_portal_scripting_whitelisted
          expect(Portal::CheckSpam.new(params: params).errors).to match(I18n.t('flash.portal.update.restrict_spam'))
          unstub_sandbox_account
        end
      end
    end
  end

  private

  def stub_sandbox_account
    allow_any_instance_of(Account).to receive(:is_sandbox_account?).and_return(true)
  end

  def unstub_sandbox_account
    allow_any_instance_of(Account).to receive(:is_sandbox_account?).and_return(false)
  end

  def stub_prod_account
    allow_any_instance_of(Account).to receive(:prod_account_id).and_return(@account.id)
  end

  def unstub_prod_account
    allow_any_instance_of(Account).to receive(:prod_account_id).and_return(nil)
  end

  def stub_portal_scripting_whitelisted
    allow_any_instance_of(Account).to receive(:portal_scripting_whitelisted?).and_return(true)
  end

  def unstub_portal_scripting_whitelisted
    allow_any_instance_of(Account).to receive(:portal_scripting_whitelisted?).and_return(false)
  end
end
