# frozen_string_literal: true
module Trial
  module AddonEmailConstants
    ADMIN_TEMPLATE = {
      business_agents: {
        trial_activated: {
          template: 'subscription_activated',
          subject: 'Your free trial of business agent license has been activated',
        },
        trial_expired: {
          template: 'subscription_expired',
          subject: "Your #{Trial::Constants::TRIAL_PERIOD_LENGTH}-day free trial of business agent license has ended"
        },
        trial_expiring: {
          template: 'subscription_expiry_reminder',
          subject: 'Your free trial of business agent license is about to expire'
        },
        trial_cancelled: {
          template: 'subscription_cancelled',
          subject: 'Your free trial of business agent license is cancelled'
        }
      }
    }

    BUSINESS_AGENTS_TEMPLATE = {
      business_agents: {
        trial_expired: {
          template: 'agent_subscription_expiry',
          subject: "Your #{Trial::Constants::TRIAL_PERIOD_LENGTH}-day free trial of business agent license has ended"
        },
        trial_cancelled: {
          template: 'agent_subscription_expiry',
          subject: "Your #{Trial::Constants::TRIAL_PERIOD_LENGTH}-day free trial of business agent license has been cancelled"
        }
      }
    }

    SUPPORT_TEMPLATE = {
      business_agents:{
        trial_activated: {
          template: 'support_subscription_activated',
          subject: ->(account) { "Business agent license free trial activated by < #{account.id}: #{account.host} >" }
        },
        trial_expired: {
          template: 'support_subscription_cancelled',
          subject: ->(account) { "Business agent license free trial has ended for < #{account.id}: #{account.host} >" }
        },
        contact_support: {
          template: 'subscription_contact_support',
          subject: ->(account) { "Business agent free trial support needed by < #{account.id}: #{account.host} >" }
        }
      }
    }

    TEMPLATE = {
      support: SUPPORT_TEMPLATE,
      business_agents: BUSINESS_AGENTS_TEMPLATE,
      admins: ADMIN_TEMPLATE
    }

    EMAIL_ACTIONS = {activated: 'trial_activated', cancelled: 'trial_cancelled', expired: 'trial_expired', expiring: 'trial_expiring'}.freeze

    CONTACT_SUPPORT = 'contact_support'.freeze
    SEND_EMAIL_TO_ADMIN = 'admins'.freeze
    SEND_EMAIL_TO_SUPPORT_TEAM = 'support'.freeze
    SEND_EMAIL_TO_BUSINESS_AGENTS = 'business_agents'.freeze

    ACTION_HANDLERS = {
      business_agents:{
        trial_activated: [SEND_EMAIL_TO_ADMIN, SEND_EMAIL_TO_SUPPORT_TEAM],
        trial_expiring: [SEND_EMAIL_TO_ADMIN],
        trial_cancelled: [SEND_EMAIL_TO_ADMIN, SEND_EMAIL_TO_BUSINESS_AGENTS],
        trial_expired: [SEND_EMAIL_TO_ADMIN, SEND_EMAIL_TO_SUPPORT_TEAM, SEND_EMAIL_TO_BUSINESS_AGENTS],
        contact_support: SEND_EMAIL_TO_SUPPORT_TEAM
      }
    }
  end
end
