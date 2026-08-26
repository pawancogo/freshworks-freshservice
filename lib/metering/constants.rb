# frozen_string_literal: true
module Metering
  module Constants
  # This is used for pricing related to transaction.
  # a) USAGE_RATE of transaction.
  # b) price_per_pack hash has subscription currencies as key and price has value.
  # c) Free transaction unit for each plan.
  # d) Threshhold limit based on which, notification are send out.
  # e) Error status: In case of this status transaction metering is restricted.
  USAGE_RATE = {
    orchestration: {
      price_per_pack: {
        1 => 250,
        2 => 215,
        3 => 16590,
        4 => 355,
        5 => 195,
        6 => 1390,
        7 => 4260
      },
      trans_count_allowed: 1000
    }
  }

  FREE_UNIT = {
    orchestration: {
      Sprout:0,
      Blossom: 0,
      Garden: 0,
      Estate: 0,
      Forest: 0,
      Starter: 1000,
      Growth: 2000,
      Pro: 5000,
      Enterprise: 20000,
      sandbox: 60000,
      trial: 20000,
      Businessteampro: 2000,
      Core: 2000,
    }
  }

  E_SIGNATURE_FREE_UNIT = {
    trial: 5,
    Starter: 5,
    Growth: 10,
    Pro: 30,
    Enterprise: 30,
    sandbox: 5,
    Businessteampro: 5
  }

  E_SIGNATURES_PER_PACK = 30

  THRESHOLD_LIMIT = {
    orchestration: [50, 80, 90, 100],
    e_signature: [50, 80, 90, 100]
  }

  BANNER_THRESHOLD_LIMIT = {
    orchestration: [50, 80, 90, 95, 100],
    webrequest: [50, 80, 90, 95, 100],
    e_signature: [100]
  }

  LIMIT_THRESHOLD_EMAILS = {
    orchestration: [50, 80, 90, 95],
    webrequest: [50, 80, 90, 95]
  }

  ERROR_STATUS = {
    orchestration: 'failed',
    webrequest: 'failure'
  }

  WEBREQUEST_TRANSACTION_LIMIT = {
    Pro: 720000,
    Enterprise: 720000,
    Sprout: 300000,
    Blossom: 300000,
    Garden: 300000,
    Estate: 300000,
    Forest: 300000,
    Starter: 300000,
    Growth: 300000,
    trial: 100000,
    sandbox: 300000,
    Core: 300000,
    Businessteampro: 300000
  }

  TRANSACTION_LIMIT = {
    e_signature: {
      trial: 5,
      Starter: 5,
      Growth: 10,
      Pro: 30,
      Enterprise: 30,
      Sprout: 5,
      Blossom: 5,
      Garden: 5,
      Estate: 5,
      Forest: 5,
      sandbox: 5,
      Businessteampro: 5
    }
  }

  NODE_MAPPING = {
    orchestration: { used: :used_transaction_count },
    webrequest:  { used: :webreq_used_transaction_count, email_disabled: :webreq_disable_threshold_mail },
    e_signature:  { used: :e_signature_used_transaction_count }
  }
  end
end
