# frozen_string_literal: true

RSpec.describe EntityCreationRaceConditionHandler do
  it "should return false if limit not reached" do
    key = Redis::RedisKeys.key(:workspace_addition_in_process_count, Account.current.id)
    begin
      limit_reached = EntityCreationRaceConditionHandler.creation_allowed?(5, 1, :workspace_addition_in_process_count)
      expect(limit_reached).to be_falsey
    ensure
      BaseRedis.remove_key(key)
    end
  end

  it "should return true if limit is reached" do
    limit_reached = EntityCreationRaceConditionHandler.creation_allowed?(5, 5, :workspace_addition_in_process_count)
    expect(limit_reached).to be_truthy
  end

  it "should return false if limit not reached" do
    key = Redis::RedisKeys.key(:workspace_addition_in_process_count, Account.current.id)
    begin
      allow(BaseRedis).to receive(:incr_key).and_return(2)
      limit_reached = EntityCreationRaceConditionHandler.creation_allowed?(5, 4, :workspace_addition_in_process_count)
      expect(limit_reached).to be_truthy
    ensure
      BaseRedis.remove_key(key)
    end
  end

  it "should decrement incremented value" do
    key = Redis::RedisKeys.key(:workspace_addition_in_process_count, Account.current.id)
    begin
      BaseRedis.incr_key(key)
      EntityCreationRaceConditionHandler.decrease_addition_in_process_key(:workspace_addition_in_process_count)
    ensure
      BaseRedis.remove_key(key)
    end
  end

  it "should not decrement if does not exists" do
    EntityCreationRaceConditionHandler.decrease_addition_in_process_key(:workspace_addition_in_process_count)
  end
end
