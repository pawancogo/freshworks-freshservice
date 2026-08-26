# frozen_string_literal: true

require 'spec_helper'

describe Handler::MeteringHandler do
  it 'Should go to execute changed_trans_count' do
    allow_any_instance_of(Subscription).to receive(:active).and_return(true)
    handle_obj = Handler::MeteringHandler.new(:orchestration)
    handle_obj.remaining_trans_count(:invoice_generated)
  end

  it 'should return false for 50% threshold for e-Signature' do
    usage_detail = { total_trans: 30, used_trans: 15, comsumption_per: 50, left_trabs: 15 }
    allow_any_instance_of(Handler::MeteringHandler).to receive(:usage_detail).and_return(usage_detail)
    handle_obj = Handler::MeteringHandler.new(:e_signature)
    expect(handle_obj.check_trans_threshold).to(be_nil)
  end

  it 'should return percentage for 100% threshold for e-Signature' do
    usage_detail = { total_trans: 30, used_trans: 30, comsumption_per: 100, left_trabs: 0 }
    allow_any_instance_of(Handler::MeteringHandler).to receive(:usage_detail).and_return(usage_detail)
    handle_obj = Handler::MeteringHandler.new(:e_signature)
    expect(handle_obj.check_trans_threshold).to(eq(100))
  end

  it 'Should check trans threshold count for orchestration and not return threshold if it value is less than 50%' do
    allow(BaseRedis).to receive(:get_key).with(
      'TOTAL_TRANSACTION:1:orchestration'
    ).and_return(10000)
    allow(BaseRedis).to receive(:get_key).with(
      'USED_TRANSACTION_COUNT:1:orchestration'
    ).and_return(4000)
    handle_obj = Handler::MeteringHandler.new(:orchestration)
    result = handle_obj.check_trans_threshold()
    expect(BaseRedis).to have_received(:get_key).with('TOTAL_TRANSACTION:1:orchestration')
    expect(BaseRedis).to have_received(:get_key).with('USED_TRANSACTION_COUNT:1:orchestration')
    assert_nil result
  end

  it 'Should check trans threshold count for orchestration and return threshold if it value has reached 50%' do
    allow(BaseRedis).to receive(:get_key).with(
      'TOTAL_TRANSACTION:1:orchestration'
    ).and_return(10000)
    allow(BaseRedis).to receive(:get_key).with(
      'USED_TRANSACTION_COUNT:1:orchestration'
    ).and_return(5000)
    handle_obj = Handler::MeteringHandler.new(:orchestration)
    result = handle_obj.check_trans_threshold()
    expect(BaseRedis).to have_received(:get_key).with('TOTAL_TRANSACTION:1:orchestration')
    expect(BaseRedis).to have_received(:get_key).with('USED_TRANSACTION_COUNT:1:orchestration')
    expect(result).to eq(50)
  end

  it 'Should check trans threshold count for orchestration and return threshold if it value lies between 50-51%' do
    allow(BaseRedis).to receive(:get_key).with(
      'TOTAL_TRANSACTION:1:orchestration'
    ).and_return(10000)
    allow(BaseRedis).to receive(:get_key).with(
      'USED_TRANSACTION_COUNT:1:orchestration'
    ).and_return(5001)
    handle_obj = Handler::MeteringHandler.new(:orchestration)
    result = handle_obj.check_trans_threshold()
    expect(BaseRedis).to have_received(:get_key).with('TOTAL_TRANSACTION:1:orchestration')
    expect(BaseRedis).to have_received(:get_key).with('USED_TRANSACTION_COUNT:1:orchestration')
    expect(result).to eq(50)
  end

  it 'Should check trans threshold count for orchestration and return threshold if it value has reached 80%' do
    allow(BaseRedis).to receive(:get_key).with(
      'TOTAL_TRANSACTION:1:orchestration'
    ).and_return(10000)
    allow(BaseRedis).to receive(:get_key).with(
      'USED_TRANSACTION_COUNT:1:orchestration'
    ).and_return(8000)
    handle_obj = Handler::MeteringHandler.new(:orchestration)
    result = handle_obj.check_trans_threshold()
    expect(BaseRedis).to have_received(:get_key).with('TOTAL_TRANSACTION:1:orchestration')
    expect(BaseRedis).to have_received(:get_key).with('USED_TRANSACTION_COUNT:1:orchestration')
    expect(result).to eq(80)
  end

  it 'Should check trans threshold count for orchestration and return threshold if it value lies between 80-81%' do
    allow(BaseRedis).to receive(:get_key).with(
      'TOTAL_TRANSACTION:1:orchestration'
    ).and_return(10000)
    allow(BaseRedis).to receive(:get_key).with(
      'USED_TRANSACTION_COUNT:1:orchestration'
    ).and_return(8001)
    handle_obj = Handler::MeteringHandler.new(:orchestration)
    result = handle_obj.check_trans_threshold()
    expect(BaseRedis).to have_received(:get_key).with('TOTAL_TRANSACTION:1:orchestration')
    expect(BaseRedis).to have_received(:get_key).with('USED_TRANSACTION_COUNT:1:orchestration')
    expect(result).to eq(80)
  end

  it 'Should check trans threshold count for orchestration and not return threshold if it value has reached 81%' do
    allow(BaseRedis).to receive(:get_key).with(
      'TOTAL_TRANSACTION:1:orchestration'
    ).and_return(10000)
    allow(BaseRedis).to receive(:get_key).with(
      'USED_TRANSACTION_COUNT:1:orchestration'
    ).and_return(8100)
    handle_obj = Handler::MeteringHandler.new(:orchestration)
    result = handle_obj.check_trans_threshold()
    expect(BaseRedis).to have_received(:get_key).with('TOTAL_TRANSACTION:1:orchestration')
    expect(BaseRedis).to have_received(:get_key).with('USED_TRANSACTION_COUNT:1:orchestration')
    assert_nil result
  end

  it 'Should check trans threshold count for orchestration and return threshold if it value has reached 90%' do
    allow(BaseRedis).to receive(:get_key).with(
      'TOTAL_TRANSACTION:1:orchestration'
    ).and_return(10000)
    allow(BaseRedis).to receive(:get_key).with(
      'USED_TRANSACTION_COUNT:1:orchestration'
    ).and_return(9000)
    handle_obj = Handler::MeteringHandler.new(:orchestration)
    result = handle_obj.check_trans_threshold()
    expect(BaseRedis).to have_received(:get_key).with('TOTAL_TRANSACTION:1:orchestration')
    expect(BaseRedis).to have_received(:get_key).with('USED_TRANSACTION_COUNT:1:orchestration')
    expect(result).to eq(90)
  end

  it 'Should check trans threshold count for orchestration and return threshold if it value lies between 90-91%' do
    allow(BaseRedis).to receive(:get_key).with(
      'TOTAL_TRANSACTION:1:orchestration'
    ).and_return(10000)
    allow(BaseRedis).to receive(:get_key).with(
      'USED_TRANSACTION_COUNT:1:orchestration'
    ).and_return(9001)
    handle_obj = Handler::MeteringHandler.new(:orchestration)
    result = handle_obj.check_trans_threshold()
    expect(BaseRedis).to have_received(:get_key).with('TOTAL_TRANSACTION:1:orchestration')
    expect(BaseRedis).to have_received(:get_key).with('USED_TRANSACTION_COUNT:1:orchestration')
    expect(result).to eq(90)
  end

  it 'Should check trans threshold count for orchestration and not return threshold if it value has reached 91%' do
    allow(BaseRedis).to receive(:get_key).with(
      'TOTAL_TRANSACTION:1:orchestration'
    ).and_return(10000)
    allow(BaseRedis).to receive(:get_key).with(
      'USED_TRANSACTION_COUNT:1:orchestration'
    ).and_return(9100)
    handle_obj = Handler::MeteringHandler.new(:orchestration)
    result = handle_obj.check_trans_threshold()
    expect(BaseRedis).to have_received(:get_key).with('TOTAL_TRANSACTION:1:orchestration')
    expect(BaseRedis).to have_received(:get_key).with('USED_TRANSACTION_COUNT:1:orchestration')
    assert_nil result
  end

  it 'Should check trans threshold count for orchestration and return threshold if it value has reached 95%' do
    allow(BaseRedis).to receive(:get_key).with(
      'TOTAL_TRANSACTION:1:orchestration'
    ).and_return(10000)
    allow(BaseRedis).to receive(:get_key).with(
      'USED_TRANSACTION_COUNT:1:orchestration'
    ).and_return(9500)
    handle_obj = Handler::MeteringHandler.new(:orchestration)
    result = handle_obj.check_trans_threshold()
    expect(BaseRedis).to have_received(:get_key).with('TOTAL_TRANSACTION:1:orchestration')
    expect(BaseRedis).to have_received(:get_key).with('USED_TRANSACTION_COUNT:1:orchestration')
    expect(result).to eq(95)
  end

  it 'Should check trans threshold count for orchestration and return threshold if it value lies between 95-96%' do
    allow(BaseRedis).to receive(:get_key).with(
      'TOTAL_TRANSACTION:1:orchestration'
    ).and_return(10000)
    allow(BaseRedis).to receive(:get_key).with(
      'USED_TRANSACTION_COUNT:1:orchestration'
    ).and_return(9501)
    handle_obj = Handler::MeteringHandler.new(:orchestration)
    result = handle_obj.check_trans_threshold()
    expect(BaseRedis).to have_received(:get_key).with('TOTAL_TRANSACTION:1:orchestration')
    expect(BaseRedis).to have_received(:get_key).with('USED_TRANSACTION_COUNT:1:orchestration')
    expect(result).to eq(95)
  end

  it 'Should check trans threshold count for orchestration and not return threshold if it value has reached 96%' do
    allow(BaseRedis).to receive(:get_key).with(
      'TOTAL_TRANSACTION:1:orchestration'
    ).and_return(10000)
    allow(BaseRedis).to receive(:get_key).with(
      'USED_TRANSACTION_COUNT:1:orchestration'
    ).and_return(9600)
    handle_obj = Handler::MeteringHandler.new(:orchestration)
    result = handle_obj.check_trans_threshold()
    expect(BaseRedis).to have_received(:get_key).with('TOTAL_TRANSACTION:1:orchestration')
    expect(BaseRedis).to have_received(:get_key).with('USED_TRANSACTION_COUNT:1:orchestration')
    assert_nil result
  end

  it 'Should check trans threshold count for orchestration and return threshold if it value has reached 100%' do
    allow(BaseRedis).to receive(:get_key).with(
      'TOTAL_TRANSACTION:1:orchestration'
    ).and_return(10000)
    allow(BaseRedis).to receive(:get_key).with(
      'USED_TRANSACTION_COUNT:1:orchestration'
    ).and_return(10000)
    handle_obj = Handler::MeteringHandler.new(:orchestration)
    result = handle_obj.check_trans_threshold()
    expect(BaseRedis).to have_received(:get_key).with('TOTAL_TRANSACTION:1:orchestration')
    expect(BaseRedis).to have_received(:get_key).with('USED_TRANSACTION_COUNT:1:orchestration')
    expect(result).to eq(100)
  end

  it 'Should check trans threshold count for orchestration and return threshold if it value lies between 100-101%' do
    allow(BaseRedis).to receive(:get_key).with(
      'TOTAL_TRANSACTION:1:orchestration'
    ).and_return(10000)
    allow(BaseRedis).to receive(:get_key).with(
      'USED_TRANSACTION_COUNT:1:orchestration'
    ).and_return(10001)
    handle_obj = Handler::MeteringHandler.new(:orchestration)
    result = handle_obj.check_trans_threshold()
    expect(BaseRedis).to have_received(:get_key).with('TOTAL_TRANSACTION:1:orchestration')
    expect(BaseRedis).to have_received(:get_key).with('USED_TRANSACTION_COUNT:1:orchestration')
    expect(result).to eq(100)
  end

  it 'Should check trans threshold count for orchestration and not return threshold if it value has reached 101%' do
    allow(BaseRedis).to receive(:get_key).with(
      'TOTAL_TRANSACTION:1:orchestration'
    ).and_return(10000)
    allow(BaseRedis).to receive(:get_key).with(
      'USED_TRANSACTION_COUNT:1:orchestration'
    ).and_return(10100)
    handle_obj = Handler::MeteringHandler.new(:orchestration)
    result = handle_obj.check_trans_threshold()
    expect(BaseRedis).to have_received(:get_key).with('TOTAL_TRANSACTION:1:orchestration')
    expect(BaseRedis).to have_received(:get_key).with('USED_TRANSACTION_COUNT:1:orchestration')
    assert_nil result
  end

  it 'Should not send threshold email if value is less than 50% for orchestration module' do
    allow(BaseRedis).to receive(:incrby).with(
      'USED_TRANSACTION_COUNT:1:orchestration', 1
    ).and_return(nil)
    allow(BaseRedis).to receive(:get_key).with(
      'TOTAL_TRANSACTION:1:orchestration'
    ).and_return(10000)
    allow(BaseRedis).to receive(:get_key).with(
      'USED_TRANSACTION_COUNT:1:orchestration'
    ).and_return(4000)
    allow(UserNotifier).to receive(:send_with_sidekiq)
    handle_obj = Handler::MeteringHandler.new(:orchestration)
    handle_obj.orchestration_increment_count()
    expect(BaseRedis).to have_received(:incrby).with('USED_TRANSACTION_COUNT:1:orchestration', 1)
    expect(BaseRedis).to have_received(:get_key).with('TOTAL_TRANSACTION:1:orchestration')
    expect(BaseRedis).to have_received(:get_key).with('USED_TRANSACTION_COUNT:1:orchestration')
    expect(UserNotifier).not_to have_received(:send_with_sidekiq)
  end

  it 'Should send threshold email if value has reached 50% for orchestration module' do
    allow(BaseRedis).to receive(:incrby).with(
      'USED_TRANSACTION_COUNT:1:orchestration', 1
    ).and_return(nil)
    allow(BaseRedis).to receive(:get_key).with(
      'TOTAL_TRANSACTION:1:orchestration'
    ).and_return(10000)
    allow(BaseRedis).to receive(:get_key).with(
      'USED_TRANSACTION_COUNT:1:orchestration'
    ).and_return(5000)
    allow(UserNotifier).to receive(:send_with_sidekiq).with(
      :trans_threshold_notifier_localized, Account.current, 50, "Orchestration",
      { language: "en", to_emails: ["sample@freshservice.com"], module: "orchestration" }
    ).and_return(nil)
    handle_obj = Handler::MeteringHandler.new(:orchestration)
    handle_obj.orchestration_increment_count()
    expect(BaseRedis).to have_received(:incrby).with('USED_TRANSACTION_COUNT:1:orchestration', 1)
    expect(BaseRedis).to have_received(:get_key).with('TOTAL_TRANSACTION:1:orchestration').twice
    expect(BaseRedis).to have_received(:get_key).with('USED_TRANSACTION_COUNT:1:orchestration').twice
    expect(UserNotifier).to have_received(:send_with_sidekiq).with(:trans_threshold_notifier_localized, Account.current, 50, "Orchestration",
                                                                   { language: "en", to_emails: ["sample@freshservice.com"], module: "orchestration" })
  end

  it 'Should not send threshold email if value lies between 50-51% for orchestration module' do
    allow(BaseRedis).to receive(:incrby).with(
      'USED_TRANSACTION_COUNT:1:orchestration', 1
    ).and_return(nil)
    allow(BaseRedis).to receive(:get_key).with(
      'TOTAL_TRANSACTION:1:orchestration'
    ).and_return(10000)
    allow(BaseRedis).to receive(:get_key).with(
      'USED_TRANSACTION_COUNT:1:orchestration'
    ).and_return(5001)
    allow(UserNotifier).to receive(:send_with_sidekiq)
    handle_obj = Handler::MeteringHandler.new(:orchestration)
    handle_obj.orchestration_increment_count()
    expect(BaseRedis).to have_received(:incrby).with('USED_TRANSACTION_COUNT:1:orchestration', 1)
    expect(BaseRedis).to have_received(:get_key).with('TOTAL_TRANSACTION:1:orchestration').twice
    expect(BaseRedis).to have_received(:get_key).with('USED_TRANSACTION_COUNT:1:orchestration').twice
    expect(UserNotifier).not_to have_received(:send_with_sidekiq)
  end

  it 'Should send threshold email if value has reached 80% for orchestration module' do
    allow(BaseRedis).to receive(:incrby).with(
      'USED_TRANSACTION_COUNT:1:orchestration', 1
    ).and_return(nil)
    allow(BaseRedis).to receive(:get_key).with(
      'TOTAL_TRANSACTION:1:orchestration'
    ).and_return(10000)
    allow(BaseRedis).to receive(:get_key).with(
      'USED_TRANSACTION_COUNT:1:orchestration'
    ).and_return(8000)
    allow(UserNotifier).to receive(:send_with_sidekiq).with(
      :trans_threshold_notifier_localized, Account.current, 80, "Orchestration",
      { language: "en", to_emails: ["sample@freshservice.com"], module: "orchestration" }
    ).and_return(nil)
    handle_obj = Handler::MeteringHandler.new(:orchestration)
    handle_obj.orchestration_increment_count()
    expect(BaseRedis).to have_received(:incrby).with('USED_TRANSACTION_COUNT:1:orchestration', 1)
    expect(BaseRedis).to have_received(:get_key).with('TOTAL_TRANSACTION:1:orchestration').twice
    expect(BaseRedis).to have_received(:get_key).with('USED_TRANSACTION_COUNT:1:orchestration').twice
    expect(UserNotifier).to have_received(:send_with_sidekiq).with(:trans_threshold_notifier_localized, Account.current, 80, "Orchestration",
                                                                   { language: "en", to_emails: ["sample@freshservice.com"], module: "orchestration" })
  end

  it 'Should not send threshold email if value lies between 80-81% for orchestration module (LIMIT_THRESHOLD_EMAILS requires exact percentage boundary)' do
    allow(BaseRedis).to receive(:incrby).with(
      'USED_TRANSACTION_COUNT:1:orchestration', 1
    ).and_return(nil)
    allow(BaseRedis).to receive(:get_key).with(
      'TOTAL_TRANSACTION:1:orchestration'
    ).and_return(10000)
    allow(BaseRedis).to receive(:get_key).with(
      'USED_TRANSACTION_COUNT:1:orchestration'
    ).and_return(8001)
    allow(UserNotifier).to receive(:send_with_sidekiq)
    handle_obj = Handler::MeteringHandler.new(:orchestration)
    handle_obj.orchestration_increment_count()
    expect(BaseRedis).to have_received(:incrby).with('USED_TRANSACTION_COUNT:1:orchestration', 1)
    expect(BaseRedis).to have_received(:get_key).with('TOTAL_TRANSACTION:1:orchestration').twice
    expect(BaseRedis).to have_received(:get_key).with('USED_TRANSACTION_COUNT:1:orchestration').twice
    expect(UserNotifier).not_to have_received(:send_with_sidekiq)
  end

  it 'Should not send threshold email if value has reached 81% for orchestration module' do
    allow(BaseRedis).to receive(:incrby).with(
      'USED_TRANSACTION_COUNT:1:orchestration', 1
    ).and_return(nil)
    allow(BaseRedis).to receive(:get_key).with(
      'TOTAL_TRANSACTION:1:orchestration'
    ).and_return(10000)
    allow(BaseRedis).to receive(:get_key).with(
      'USED_TRANSACTION_COUNT:1:orchestration'
    ).and_return(8100)
    allow(UserNotifier).to receive(:send_with_sidekiq)
    handle_obj = Handler::MeteringHandler.new(:orchestration)
    handle_obj.orchestration_increment_count()
    expect(BaseRedis).to have_received(:incrby).with('USED_TRANSACTION_COUNT:1:orchestration', 1)
    expect(BaseRedis).to have_received(:get_key).with('TOTAL_TRANSACTION:1:orchestration')
    expect(BaseRedis).to have_received(:get_key).with('USED_TRANSACTION_COUNT:1:orchestration')
    expect(UserNotifier).not_to have_received(:send_with_sidekiq)
  end

  it 'Should send threshold email if value has reached 90% for orchestration module' do
    allow(BaseRedis).to receive(:incrby).with(
      'USED_TRANSACTION_COUNT:1:orchestration', 1
    ).and_return(nil)
    allow(BaseRedis).to receive(:get_key).with(
      'TOTAL_TRANSACTION:1:orchestration'
    ).and_return(10000)
    allow(BaseRedis).to receive(:get_key).with(
      'USED_TRANSACTION_COUNT:1:orchestration'
    ).and_return(9000)
    allow(UserNotifier).to receive(:send_with_sidekiq).with(
      :trans_threshold_notifier_localized, Account.current, 90, "Orchestration",
      { language: "en", to_emails: ["sample@freshservice.com"], module: "orchestration" }
    ).and_return(nil)
    handle_obj = Handler::MeteringHandler.new(:orchestration)
    handle_obj.orchestration_increment_count()
    expect(BaseRedis).to have_received(:incrby).with('USED_TRANSACTION_COUNT:1:orchestration', 1)
    expect(BaseRedis).to have_received(:get_key).with('TOTAL_TRANSACTION:1:orchestration').twice
    expect(BaseRedis).to have_received(:get_key).with('USED_TRANSACTION_COUNT:1:orchestration').twice
    expect(UserNotifier).to have_received(:send_with_sidekiq).with(:trans_threshold_notifier_localized, Account.current, 90, "Orchestration",
                                                                   { language: "en", to_emails: ["sample@freshservice.com"], module: "orchestration" })
  end

  it 'Should not send threshold email if value lies between 90-91% for orchestration module (LIMIT_THRESHOLD_EMAILS requires exact percentage boundary)' do
    allow(BaseRedis).to receive(:incrby).with(
      'USED_TRANSACTION_COUNT:1:orchestration', 1
    ).and_return(nil)
    allow(BaseRedis).to receive(:get_key).with(
      'TOTAL_TRANSACTION:1:orchestration'
    ).and_return(10000)
    allow(BaseRedis).to receive(:get_key).with(
      'USED_TRANSACTION_COUNT:1:orchestration'
    ).and_return(9001)
    allow(UserNotifier).to receive(:send_with_sidekiq)
    handle_obj = Handler::MeteringHandler.new(:orchestration)
    handle_obj.orchestration_increment_count()
    expect(BaseRedis).to have_received(:incrby).with('USED_TRANSACTION_COUNT:1:orchestration', 1)
    expect(BaseRedis).to have_received(:get_key).with('TOTAL_TRANSACTION:1:orchestration').twice
    expect(BaseRedis).to have_received(:get_key).with('USED_TRANSACTION_COUNT:1:orchestration').twice
    expect(UserNotifier).not_to have_received(:send_with_sidekiq)
  end

  it 'Should not send threshold email if value has reached 91% for orchestration module' do
    allow(BaseRedis).to receive(:incrby).with(
      'USED_TRANSACTION_COUNT:1:orchestration', 1
    ).and_return(nil)
    allow(BaseRedis).to receive(:get_key).with(
      'TOTAL_TRANSACTION:1:orchestration'
    ).and_return(10000)
    allow(BaseRedis).to receive(:get_key).with(
      'USED_TRANSACTION_COUNT:1:orchestration'
    ).and_return(9100)
    allow(UserNotifier).to receive(:send_with_sidekiq)
    handle_obj = Handler::MeteringHandler.new(:orchestration)
    handle_obj.orchestration_increment_count()
    expect(BaseRedis).to have_received(:incrby).with('USED_TRANSACTION_COUNT:1:orchestration', 1)
    expect(BaseRedis).to have_received(:get_key).with('TOTAL_TRANSACTION:1:orchestration')
    expect(BaseRedis).to have_received(:get_key).with('USED_TRANSACTION_COUNT:1:orchestration')
    expect(UserNotifier).not_to have_received(:send_with_sidekiq)
  end

  it 'Should send threshold email if value has reached 95% for orchestration module' do
    allow(BaseRedis).to receive(:incrby).with(
      'USED_TRANSACTION_COUNT:1:orchestration', 1
    ).and_return(nil)
    allow(BaseRedis).to receive(:get_key).with(
      'TOTAL_TRANSACTION:1:orchestration'
    ).and_return(10000)
    allow(BaseRedis).to receive(:get_key).with(
      'USED_TRANSACTION_COUNT:1:orchestration'
    ).and_return(9500)
    allow(UserNotifier).to receive(:send_with_sidekiq).with(
      :trans_threshold_notifier_localized, Account.current, 95, "Orchestration",
      { language: "en", to_emails: ["sample@freshservice.com"], module: "orchestration" }
    ).and_return(nil)
    handle_obj = Handler::MeteringHandler.new(:orchestration)
    handle_obj.orchestration_increment_count()
    expect(BaseRedis).to have_received(:incrby).with('USED_TRANSACTION_COUNT:1:orchestration', 1)
    expect(BaseRedis).to have_received(:get_key).with('TOTAL_TRANSACTION:1:orchestration').twice
    expect(BaseRedis).to have_received(:get_key).with('USED_TRANSACTION_COUNT:1:orchestration').twice
    expect(UserNotifier).to have_received(:send_with_sidekiq).with(:trans_threshold_notifier_localized, Account.current, 95, "Orchestration",
                                                                   { language: "en", to_emails: ["sample@freshservice.com"], module: "orchestration" })
  end

  it 'Should not send threshold email if value lies between 95-96% for orchestration module (LIMIT_THRESHOLD_EMAILS requires exact percentage boundary)' do
    allow(BaseRedis).to receive(:incrby).with(
      'USED_TRANSACTION_COUNT:1:orchestration', 1
    ).and_return(nil)
    allow(BaseRedis).to receive(:get_key).with(
      'TOTAL_TRANSACTION:1:orchestration'
    ).and_return(10000)
    allow(BaseRedis).to receive(:get_key).with(
      'USED_TRANSACTION_COUNT:1:orchestration'
    ).and_return(9501)
    allow(UserNotifier).to receive(:send_with_sidekiq)
    handle_obj = Handler::MeteringHandler.new(:orchestration)
    handle_obj.orchestration_increment_count()
    expect(BaseRedis).to have_received(:incrby).with('USED_TRANSACTION_COUNT:1:orchestration', 1)
    expect(BaseRedis).to have_received(:get_key).with('TOTAL_TRANSACTION:1:orchestration').twice
    expect(BaseRedis).to have_received(:get_key).with('USED_TRANSACTION_COUNT:1:orchestration').twice
    expect(UserNotifier).not_to have_received(:send_with_sidekiq)
  end

  it 'Should not send threshold email if value has reached 96% for orchestration module' do
    allow(BaseRedis).to receive(:incrby).with(
      'USED_TRANSACTION_COUNT:1:orchestration', 1
    ).and_return(nil)
    allow(BaseRedis).to receive(:get_key).with(
      'TOTAL_TRANSACTION:1:orchestration'
    ).and_return(10000)
    allow(BaseRedis).to receive(:get_key).with(
      'USED_TRANSACTION_COUNT:1:orchestration'
    ).and_return(9600)
    allow(UserNotifier).to receive(:send_with_sidekiq)
    handle_obj = Handler::MeteringHandler.new(:orchestration)
    handle_obj.orchestration_increment_count()
    expect(BaseRedis).to have_received(:incrby).with('USED_TRANSACTION_COUNT:1:orchestration', 1)
    expect(BaseRedis).to have_received(:get_key).with('TOTAL_TRANSACTION:1:orchestration')
    expect(BaseRedis).to have_received(:get_key).with('USED_TRANSACTION_COUNT:1:orchestration')
    expect(UserNotifier).not_to have_received(:send_with_sidekiq)
  end

  it 'Should send threshold email if value has reached 100% for orchestration module' do
    allow(BaseRedis).to receive(:incrby).with(
      'USED_TRANSACTION_COUNT:1:orchestration', 1
    ).and_return(nil)
    allow(BaseRedis).to receive(:get_key).with(
      'TOTAL_TRANSACTION:1:orchestration'
    ).and_return(10000)
    allow(BaseRedis).to receive(:get_key).with(
      'USED_TRANSACTION_COUNT:1:orchestration'
    ).and_return(10000)
    allow(UserNotifier).to receive(:send_with_sidekiq).with(
      :trans_threshold_notifier_localized, Account.current, 100, "Orchestration",
      { language: "en", to_emails: ["sample@freshservice.com"], module: "orchestration" }
    ).and_return(nil)
    handle_obj = Handler::MeteringHandler.new(:orchestration)
    handle_obj.orchestration_increment_count()
    expect(BaseRedis).to have_received(:incrby).with('USED_TRANSACTION_COUNT:1:orchestration', 1)
    expect(BaseRedis).to have_received(:get_key).with('TOTAL_TRANSACTION:1:orchestration')
    expect(BaseRedis).to have_received(:get_key).with('USED_TRANSACTION_COUNT:1:orchestration')
    expect(UserNotifier).to have_received(:send_with_sidekiq).with(:trans_threshold_notifier_localized, Account.current, 100, "Orchestration",
                                                                   { language: "en", to_emails: ["sample@freshservice.com"], module: "orchestration" })
  end

  it 'Should send threshold email if value lies between 100-101% for orchestration module (integer floor maps it to 100%)' do
    allow(BaseRedis).to receive(:incrby).with(
      'USED_TRANSACTION_COUNT:1:orchestration', 1
    ).and_return(nil)
    allow(BaseRedis).to receive(:get_key).with(
      'TOTAL_TRANSACTION:1:orchestration'
    ).and_return(10000)
    allow(BaseRedis).to receive(:get_key).with(
      'USED_TRANSACTION_COUNT:1:orchestration'
    ).and_return(10001)
    allow(UserNotifier).to receive(:send_with_sidekiq).with(
      :trans_threshold_notifier_localized, Account.current, 100, "Orchestration",
      { language: "en", to_emails: ["sample@freshservice.com"], module: "orchestration" }
    ).and_return(nil)
    handle_obj = Handler::MeteringHandler.new(:orchestration)
    handle_obj.orchestration_increment_count()
    expect(BaseRedis).to have_received(:incrby).with('USED_TRANSACTION_COUNT:1:orchestration', 1)
    expect(BaseRedis).to have_received(:get_key).with('TOTAL_TRANSACTION:1:orchestration')
    expect(BaseRedis).to have_received(:get_key).with('USED_TRANSACTION_COUNT:1:orchestration')
    expect(UserNotifier).to have_received(:send_with_sidekiq).with(
      :trans_threshold_notifier_localized, Account.current, 100, "Orchestration",
      { language: "en", to_emails: ["sample@freshservice.com"], module: "orchestration" }
    )
  end

  it 'Should not send threshold email if value has reached 101% for orchestration module' do
    allow(BaseRedis).to receive(:incrby).with(
      'USED_TRANSACTION_COUNT:1:orchestration', 1
    ).and_return(nil)
    allow(BaseRedis).to receive(:get_key).with(
      'TOTAL_TRANSACTION:1:orchestration'
    ).and_return(10000)
    allow(BaseRedis).to receive(:get_key).with(
      'USED_TRANSACTION_COUNT:1:orchestration'
    ).and_return(10100)
    allow(UserNotifier).to receive(:send_with_sidekiq)
    handle_obj = Handler::MeteringHandler.new(:orchestration)
    handle_obj.orchestration_increment_count()
    expect(BaseRedis).to have_received(:incrby).with('USED_TRANSACTION_COUNT:1:orchestration', 1)
    expect(BaseRedis).to have_received(:get_key).with('TOTAL_TRANSACTION:1:orchestration')
    expect(BaseRedis).to have_received(:get_key).with('USED_TRANSACTION_COUNT:1:orchestration')
    expect(UserNotifier).not_to have_received(:send_with_sidekiq)
  end

  it 'Should not send threshold email if value is less than 50% for webrequest module' do
    allow(BaseRedis).to receive(:incrby).with(
      'WEBREQ_USED_TRANSACTION_COUNT:1:webrequest', 1
    ).and_return(nil)
    allow(BaseRedis).to receive(:get_key).with(
      'WEBREQ_USED_TRANSACTION_COUNT:1:webrequest'
    ).and_return(4000)
    allow(BaseRedis).to receive(:get_key).with(
      'WEBREQ_DISABLE_THRESHOLD_MAIL:1:webrequest'
    ).and_return(nil)
    allow(UserNotifier).to receive(:send_with_sidekiq)
    handle_obj = Handler::MeteringHandler.new(:webrequest)
    handle_obj.webrequest_increment_count()
    expect(BaseRedis).to have_received(:incrby).with('WEBREQ_USED_TRANSACTION_COUNT:1:webrequest', 1)
    expect(BaseRedis).to have_received(:get_key).with('WEBREQ_USED_TRANSACTION_COUNT:1:webrequest')
    expect(BaseRedis).not_to have_received(:get_key).with('WEBREQ_DISABLE_THRESHOLD_MAIL:1:webrequest')
    expect(UserNotifier).not_to have_received(:send_with_sidekiq)
  end

  it 'Should send threshold email if value has reached 50% for webrequest module' do
    allow(BaseRedis).to receive(:incrby).with(
      'WEBREQ_USED_TRANSACTION_COUNT:1:webrequest', 1
    ).and_return(nil)
    allow(BaseRedis).to receive(:get_key).with(
      'WEBREQ_USED_TRANSACTION_COUNT:1:webrequest'
    ).and_return(360000)
    allow(BaseRedis).to receive(:get_key).with(
      'WEBREQ_DISABLE_THRESHOLD_MAIL:1:webrequest'
    ).and_return(nil)
    allow(UserNotifier).to receive(:send_with_sidekiq).with(
      :trans_threshold_notifier_localized, Account.current, 50, "Webrequest",
      { language: "en", to_emails: ["sample@freshservice.com"], module: "webrequest" }
    ).and_return(nil)
    handle_obj = Handler::MeteringHandler.new(:webrequest)
    handle_obj.webrequest_increment_count()
    expect(BaseRedis).to have_received(:incrby).with('WEBREQ_USED_TRANSACTION_COUNT:1:webrequest', 1)
    expect(BaseRedis).to have_received(:get_key).with('WEBREQ_USED_TRANSACTION_COUNT:1:webrequest').twice
    expect(BaseRedis).to have_received(:get_key).with('WEBREQ_DISABLE_THRESHOLD_MAIL:1:webrequest')
    expect(UserNotifier).to have_received(:send_with_sidekiq).with(:trans_threshold_notifier_localized, Account.current, 50, "Webrequest",
                                                                   { language: "en", to_emails: ["sample@freshservice.com"], module: "webrequest" })
  end

  it 'Should not send threshold email if value lies between 50-51% for webrequest module' do
    allow(BaseRedis).to receive(:incrby).with(
      'WEBREQ_USED_TRANSACTION_COUNT:1:webrequest', 1
    ).and_return(nil)
    allow(BaseRedis).to receive(:get_key).with(
      'WEBREQ_USED_TRANSACTION_COUNT:1:webrequest'
    ).and_return(360001)
    allow(BaseRedis).to receive(:get_key).with(
      'WEBREQ_DISABLE_THRESHOLD_MAIL:1:webrequest'
    ).and_return(nil)
    allow(UserNotifier).to receive(:send_with_sidekiq)
    handle_obj = Handler::MeteringHandler.new(:webrequest)
    handle_obj.webrequest_increment_count()
    expect(BaseRedis).to have_received(:incrby).with('WEBREQ_USED_TRANSACTION_COUNT:1:webrequest', 1)
    expect(BaseRedis).to have_received(:get_key).with('WEBREQ_USED_TRANSACTION_COUNT:1:webrequest').twice
    expect(BaseRedis).not_to have_received(:get_key).with('WEBREQ_DISABLE_THRESHOLD_MAIL:1:webrequest')
    expect(UserNotifier).not_to have_received(:send_with_sidekiq)
  end

  it 'Should not send threshold email if value has reached 51% for webrequest module' do
    allow(BaseRedis).to receive(:incrby).with(
      'WEBREQ_USED_TRANSACTION_COUNT:1:webrequest', 1
    ).and_return(nil)
    allow(BaseRedis).to receive(:get_key).with(
      'WEBREQ_USED_TRANSACTION_COUNT:1:webrequest'
    ).and_return(367200)
    allow(BaseRedis).to receive(:get_key).with(
      'WEBREQ_DISABLE_THRESHOLD_MAIL:1:webrequest'
    ).and_return(nil)
    allow(UserNotifier).to receive(:send_with_sidekiq)
    handle_obj = Handler::MeteringHandler.new(:webrequest)
    handle_obj.webrequest_increment_count()
    expect(BaseRedis).to have_received(:incrby).with('WEBREQ_USED_TRANSACTION_COUNT:1:webrequest', 1)
    expect(BaseRedis).to have_received(:get_key).with('WEBREQ_USED_TRANSACTION_COUNT:1:webrequest')
    expect(BaseRedis).not_to have_received(:get_key).with('WEBREQ_DISABLE_THRESHOLD_MAIL:1:webrequest')
    expect(UserNotifier).not_to have_received(:send_with_sidekiq)
  end

  it 'Should send threshold email if value has reached 80% for webrequest module' do
    allow(BaseRedis).to receive(:incrby).with(
      'WEBREQ_USED_TRANSACTION_COUNT:1:webrequest', 1
    ).and_return(nil)
    allow(BaseRedis).to receive(:get_key).with(
      'WEBREQ_USED_TRANSACTION_COUNT:1:webrequest'
    ).and_return(576000)
    allow(BaseRedis).to receive(:get_key).with(
      'WEBREQ_DISABLE_THRESHOLD_MAIL:1:webrequest'
    ).and_return(nil)
    allow(UserNotifier).to receive(:send_with_sidekiq).with(
      :trans_threshold_notifier_localized, Account.current, 80, "Webrequest",
      { language: "en", to_emails: ["sample@freshservice.com"], module: "webrequest" }
    ).and_return(nil)
    handle_obj = Handler::MeteringHandler.new(:webrequest)
    handle_obj.webrequest_increment_count()
    expect(BaseRedis).to have_received(:incrby).with('WEBREQ_USED_TRANSACTION_COUNT:1:webrequest', 1)
    expect(BaseRedis).to have_received(:get_key).with('WEBREQ_USED_TRANSACTION_COUNT:1:webrequest').twice
    expect(BaseRedis).to have_received(:get_key).with('WEBREQ_DISABLE_THRESHOLD_MAIL:1:webrequest')
    expect(UserNotifier).to have_received(:send_with_sidekiq).with(:trans_threshold_notifier_localized, Account.current, 80, "Webrequest",
                                                                   { language: "en", to_emails: ["sample@freshservice.com"], module: "webrequest" })
  end

  it 'Should not send threshold email if value lies between 80-81% for webrequest module and number of mails sent is 1' do
    allow(BaseRedis).to receive(:incrby).with(
      'WEBREQ_USED_TRANSACTION_COUNT:1:webrequest', 1
    ).and_return(nil)
    allow(BaseRedis).to receive(:get_key).with(
      'WEBREQ_USED_TRANSACTION_COUNT:1:webrequest'
    ).and_return(576001)
    allow(BaseRedis).to receive(:get_key).with(
      'WEBREQ_DISABLE_THRESHOLD_MAIL:1:webrequest'
    ).and_return(nil)
    allow(UserNotifier).to receive(:send_with_sidekiq)
    handle_obj = Handler::MeteringHandler.new(:webrequest)
    handle_obj.webrequest_increment_count()
    expect(BaseRedis).to have_received(:incrby).with('WEBREQ_USED_TRANSACTION_COUNT:1:webrequest', 1)
    expect(BaseRedis).to have_received(:get_key).with('WEBREQ_USED_TRANSACTION_COUNT:1:webrequest').twice
    expect(BaseRedis).not_to have_received(:get_key).with('WEBREQ_DISABLE_THRESHOLD_MAIL:1:webrequest')
    expect(UserNotifier).not_to have_received(:send_with_sidekiq)
  end

  it 'Should not send threshold email if value has reached 81% for webrequest module' do
    allow(BaseRedis).to receive(:incrby).with(
      'WEBREQ_USED_TRANSACTION_COUNT:1:webrequest', 1
    ).and_return(nil)
    allow(BaseRedis).to receive(:get_key).with(
      'WEBREQ_USED_TRANSACTION_COUNT:1:webrequest'
    ).and_return(583200)
    allow(BaseRedis).to receive(:get_key).with(
      'WEBREQ_DISABLE_THRESHOLD_MAIL:1:webrequest'
    ).and_return(nil)
    allow(UserNotifier).to receive(:send_with_sidekiq)
    handle_obj = Handler::MeteringHandler.new(:webrequest)
    handle_obj.webrequest_increment_count()
    expect(BaseRedis).to have_received(:incrby).with('WEBREQ_USED_TRANSACTION_COUNT:1:webrequest', 1)
    expect(BaseRedis).to have_received(:get_key).with('WEBREQ_USED_TRANSACTION_COUNT:1:webrequest')
    expect(BaseRedis).not_to have_received(:get_key).with('WEBREQ_DISABLE_THRESHOLD_MAIL:1:webrequest')
    expect(UserNotifier).not_to have_received(:send_with_sidekiq)
  end

  it 'Should send threshold email if value has reached 90% for webrequest module' do
    allow(BaseRedis).to receive(:incrby).with(
      'WEBREQ_USED_TRANSACTION_COUNT:1:webrequest', 1
    ).and_return(nil)
    allow(BaseRedis).to receive(:get_key).with(
      'WEBREQ_USED_TRANSACTION_COUNT:1:webrequest'
    ).and_return(648000)
    allow(BaseRedis).to receive(:get_key).with(
      'WEBREQ_DISABLE_THRESHOLD_MAIL:1:webrequest'
    ).and_return(nil)
    allow(UserNotifier).to receive(:send_with_sidekiq).with(
      :trans_threshold_notifier_localized, Account.current, 90, "Webrequest",
      { language: "en", to_emails: ["sample@freshservice.com"], module: "webrequest" }
    ).and_return(nil)
    handle_obj = Handler::MeteringHandler.new(:webrequest)
    handle_obj.webrequest_increment_count()
    expect(BaseRedis).to have_received(:incrby).with('WEBREQ_USED_TRANSACTION_COUNT:1:webrequest', 1)
    expect(BaseRedis).to have_received(:get_key).with('WEBREQ_USED_TRANSACTION_COUNT:1:webrequest').twice
    expect(BaseRedis).to have_received(:get_key).with('WEBREQ_DISABLE_THRESHOLD_MAIL:1:webrequest')
    expect(UserNotifier).to have_received(:send_with_sidekiq).with(:trans_threshold_notifier_localized, Account.current, 90, "Webrequest",
                                                                   { language: "en", to_emails: ["sample@freshservice.com"], module: "webrequest" })
  end

  it 'Should not send threshold email if value lies between 90-91% for webrequest module and number of mails sent is 10' do
    allow(BaseRedis).to receive(:incrby).with(
      'WEBREQ_USED_TRANSACTION_COUNT:1:webrequest', 1
    ).and_return(nil)
    allow(BaseRedis).to receive(:get_key).with(
      'WEBREQ_USED_TRANSACTION_COUNT:1:webrequest'
    ).and_return(648010)
    allow(BaseRedis).to receive(:get_key).with(
      'WEBREQ_DISABLE_THRESHOLD_MAIL:1:webrequest'
    ).and_return(nil)
    allow(UserNotifier).to receive(:send_with_sidekiq)
    handle_obj = Handler::MeteringHandler.new(:webrequest)
    handle_obj.webrequest_increment_count()
    expect(BaseRedis).to have_received(:incrby).with('WEBREQ_USED_TRANSACTION_COUNT:1:webrequest', 1)
    expect(BaseRedis).to have_received(:get_key).with('WEBREQ_USED_TRANSACTION_COUNT:1:webrequest').twice
    expect(BaseRedis).not_to have_received(:get_key).with('WEBREQ_DISABLE_THRESHOLD_MAIL:1:webrequest')
    expect(UserNotifier).not_to have_received(:send_with_sidekiq)
  end

  it 'Should not send threshold email if value has reached 91% for webrequest module' do
    allow(BaseRedis).to receive(:incrby).with(
      'WEBREQ_USED_TRANSACTION_COUNT:1:webrequest', 1
    ).and_return(nil)
    allow(BaseRedis).to receive(:get_key).with(
      'WEBREQ_USED_TRANSACTION_COUNT:1:webrequest'
    ).and_return(655200)
    allow(BaseRedis).to receive(:get_key).with(
      'WEBREQ_DISABLE_THRESHOLD_MAIL:1:webrequest'
    ).and_return(nil)
    allow(UserNotifier).to receive(:send_with_sidekiq)
    handle_obj = Handler::MeteringHandler.new(:webrequest)
    handle_obj.webrequest_increment_count()
    expect(BaseRedis).to have_received(:incrby).with('WEBREQ_USED_TRANSACTION_COUNT:1:webrequest', 1)
    expect(BaseRedis).to have_received(:get_key).with('WEBREQ_USED_TRANSACTION_COUNT:1:webrequest')
    expect(BaseRedis).not_to have_received(:get_key).with('WEBREQ_DISABLE_THRESHOLD_MAIL:1:webrequest')
    expect(UserNotifier).not_to have_received(:send_with_sidekiq)
  end

  it 'Should send threshold email if value has reached 95% for webrequest module' do
    allow(BaseRedis).to receive(:incrby).with(
      'WEBREQ_USED_TRANSACTION_COUNT:1:webrequest', 1
    ).and_return(nil)
    allow(BaseRedis).to receive(:get_key).with(
      'WEBREQ_USED_TRANSACTION_COUNT:1:webrequest'
    ).and_return(684000)
    allow(BaseRedis).to receive(:get_key).with(
      'WEBREQ_DISABLE_THRESHOLD_MAIL:1:webrequest'
    ).and_return(nil)
    allow(UserNotifier).to receive(:send_with_sidekiq).with(
      :trans_threshold_notifier_localized, Account.current, 95, "Webrequest",
      { language: "en", to_emails: ["sample@freshservice.com"], module: "webrequest" }
    ).and_return(nil)
    handle_obj = Handler::MeteringHandler.new(:webrequest)
    handle_obj.webrequest_increment_count()
    expect(BaseRedis).to have_received(:incrby).with('WEBREQ_USED_TRANSACTION_COUNT:1:webrequest', 1)
    expect(BaseRedis).to have_received(:get_key).with('WEBREQ_USED_TRANSACTION_COUNT:1:webrequest').twice
    expect(BaseRedis).to have_received(:get_key).with('WEBREQ_DISABLE_THRESHOLD_MAIL:1:webrequest')
    expect(UserNotifier).to have_received(:send_with_sidekiq).with(:trans_threshold_notifier_localized, Account.current, 95, "Webrequest",
                                                                   { language: "en", to_emails: ["sample@freshservice.com"], module: "webrequest" })
  end

  it 'Should not send threshold email if value lies between 95-96% for webrequest module and number of mails sent is 1' do
    allow(BaseRedis).to receive(:incrby).with(
      'WEBREQ_USED_TRANSACTION_COUNT:1:webrequest', 1
    ).and_return(nil)
    allow(BaseRedis).to receive(:get_key).with(
      'WEBREQ_USED_TRANSACTION_COUNT:1:webrequest'
    ).and_return(684001)
    allow(BaseRedis).to receive(:get_key).with(
      'WEBREQ_DISABLE_THRESHOLD_MAIL:1:webrequest'
    ).and_return(nil)
    allow(UserNotifier).to receive(:send_with_sidekiq)
    handle_obj = Handler::MeteringHandler.new(:webrequest)
    handle_obj.webrequest_increment_count()
    expect(BaseRedis).to have_received(:incrby).with('WEBREQ_USED_TRANSACTION_COUNT:1:webrequest', 1)
    expect(BaseRedis).to have_received(:get_key).with('WEBREQ_USED_TRANSACTION_COUNT:1:webrequest').twice
    expect(BaseRedis).not_to have_received(:get_key).with('WEBREQ_DISABLE_THRESHOLD_MAIL:1:webrequest')
    expect(UserNotifier).not_to have_received(:send_with_sidekiq)
  end

  it 'Should not send threshold email if value has reached 96% for webrequest module' do
    allow(BaseRedis).to receive(:incrby).with(
      'WEBREQ_USED_TRANSACTION_COUNT:1:webrequest', 1
    ).and_return(nil)
    allow(BaseRedis).to receive(:get_key).with(
      'WEBREQ_USED_TRANSACTION_COUNT:1:webrequest'
    ).and_return(691200)
    allow(BaseRedis).to receive(:get_key).with(
      'WEBREQ_DISABLE_THRESHOLD_MAIL:1:webrequest'
    ).and_return(nil)
    allow(UserNotifier).to receive(:send_with_sidekiq)
    handle_obj = Handler::MeteringHandler.new(:webrequest)
    handle_obj.webrequest_increment_count()
    expect(BaseRedis).to have_received(:incrby).with('WEBREQ_USED_TRANSACTION_COUNT:1:webrequest', 1)
    expect(BaseRedis).to have_received(:get_key).with('WEBREQ_USED_TRANSACTION_COUNT:1:webrequest')
    expect(BaseRedis).not_to have_received(:get_key).with('WEBREQ_DISABLE_THRESHOLD_MAIL:1:webrequest')
    expect(UserNotifier).not_to have_received(:send_with_sidekiq)
  end

  it 'Should send threshold email if value has reached 100% for webrequest module' do
    allow(BaseRedis).to receive(:incrby).with(
      'WEBREQ_USED_TRANSACTION_COUNT:1:webrequest', 1
    ).and_return(nil)
    allow(BaseRedis).to receive(:get_key).with(
      'WEBREQ_USED_TRANSACTION_COUNT:1:webrequest'
    ).and_return(720000)
    allow(BaseRedis).to receive(:get_key).with(
      'WEBREQ_DISABLE_THRESHOLD_MAIL:1:webrequest'
    ).and_return(nil)
    allow(UserNotifier).to receive(:send_with_sidekiq).with(
      :trans_threshold_notifier_localized, Account.current, 100, "Webrequest",
      { language: "en", to_emails: ["sample@freshservice.com"], module: "webrequest" }
    ).and_return(nil)
    handle_obj = Handler::MeteringHandler.new(:webrequest)
    handle_obj.webrequest_increment_count()
    expect(BaseRedis).to have_received(:incrby).with('WEBREQ_USED_TRANSACTION_COUNT:1:webrequest', 1)
    expect(BaseRedis).to have_received(:get_key).with('WEBREQ_USED_TRANSACTION_COUNT:1:webrequest')
    expect(BaseRedis).to have_received(:get_key).with('WEBREQ_DISABLE_THRESHOLD_MAIL:1:webrequest')
    expect(UserNotifier).to have_received(:send_with_sidekiq).with(:trans_threshold_notifier_localized, Account.current, 100, "Webrequest",
                                                                   { language: "en", to_emails: ["sample@freshservice.com"], module: "webrequest" })
  end

  it 'Should send threshold email if value lies between 100-101% for webrequest module' do
    allow(BaseRedis).to receive(:incrby).with(
      'WEBREQ_USED_TRANSACTION_COUNT:1:webrequest', 1
    ).and_return(nil)
    allow(BaseRedis).to receive(:get_key).with(
      'WEBREQ_USED_TRANSACTION_COUNT:1:webrequest'
    ).and_return(720001)
    allow(BaseRedis).to receive(:get_key).with(
      'WEBREQ_DISABLE_THRESHOLD_MAIL:1:webrequest'
    ).and_return(nil)
    allow(UserNotifier).to receive(:send_with_sidekiq).with(
      :trans_threshold_notifier_localized, Account.current, 100, "Webrequest",
      { language: "en", to_emails: ["sample@freshservice.com"], module: "webrequest" }
    ).and_return(nil)
    handle_obj = Handler::MeteringHandler.new(:webrequest)
    handle_obj.webrequest_increment_count()
    expect(BaseRedis).to have_received(:incrby).with('WEBREQ_USED_TRANSACTION_COUNT:1:webrequest', 1)
    expect(BaseRedis).to have_received(:get_key).with('WEBREQ_USED_TRANSACTION_COUNT:1:webrequest')
    expect(BaseRedis).to have_received(:get_key).with('WEBREQ_DISABLE_THRESHOLD_MAIL:1:webrequest')
    expect(UserNotifier).to have_received(:send_with_sidekiq).with(:trans_threshold_notifier_localized, Account.current, 100, "Webrequest",
                                                                   { language: "en", to_emails: ["sample@freshservice.com"], module: "webrequest" })
  end

  it 'Should not send threshold email if value has reached 101% for webrequest module' do
    allow(BaseRedis).to receive(:incrby).with(
      'WEBREQ_USED_TRANSACTION_COUNT:1:webrequest', 1
    ).and_return(nil)
    allow(BaseRedis).to receive(:get_key).with(
      'WEBREQ_USED_TRANSACTION_COUNT:1:webrequest'
    ).and_return(727200)
    allow(BaseRedis).to receive(:get_key).with(
      'WEBREQ_DISABLE_THRESHOLD_MAIL:1:webrequest'
    ).and_return(nil)
    allow(UserNotifier).to receive(:send_with_sidekiq)
    handle_obj = Handler::MeteringHandler.new(:webrequest)
    handle_obj.webrequest_increment_count()
    expect(BaseRedis).to have_received(:incrby).with('WEBREQ_USED_TRANSACTION_COUNT:1:webrequest', 1)
    expect(BaseRedis).to have_received(:get_key).with('WEBREQ_USED_TRANSACTION_COUNT:1:webrequest')
    expect(BaseRedis).not_to have_received(:get_key).with('WEBREQ_DISABLE_THRESHOLD_MAIL:1:webrequest')
    expect(UserNotifier).not_to have_received(:send_with_sidekiq)
  end

  it 'Should not send web request threshold email if it is disabled for the account' do
    allow(BaseRedis).to receive(:incrby).with(
      'WEBREQ_USED_TRANSACTION_COUNT:1:webrequest', 1
    ).and_return(nil)
    allow(BaseRedis).to receive(:get_key).with(
      'WEBREQ_USED_TRANSACTION_COUNT:1:webrequest'
    ).and_return(684000)
    allow(BaseRedis).to receive(:get_key).with(
      'WEBREQ_DISABLE_THRESHOLD_MAIL:1:webrequest'
    ).and_return(true)
    allow(UserNotifier).to receive(:send_with_sidekiq).with(
      :trans_threshold_notifier_localized, Account.current, 95, "Webrequest",
      { language: "en", to_emails: ["sample@freshservice.com"], module: "webrequest" }
    ).and_return(nil)
    handle_obj = Handler::MeteringHandler.new(:webrequest)
    handle_obj.webrequest_increment_count()
    expect(BaseRedis).to have_received(:incrby).with('WEBREQ_USED_TRANSACTION_COUNT:1:webrequest', 1)
    expect(BaseRedis).to have_received(:get_key).with('WEBREQ_USED_TRANSACTION_COUNT:1:webrequest').twice
    expect(BaseRedis).to have_received(:get_key).with('WEBREQ_DISABLE_THRESHOLD_MAIL:1:webrequest')
    expect(UserNotifier).not_to have_received(:send_with_sidekiq).with(:trans_threshold_notifier_localized, Account.current, 95, "Webrequest",
                                                                       { language: "en", to_emails: ["sample@freshservice.com"], module: "webrequest" })
  end
end
