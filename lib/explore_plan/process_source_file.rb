# frozen_string_literal: true

# Input Structure
# {
#   "1":[
#         {
#             "value": 0,
#             "name": "round_robin",
#             "segment": "SMB",
#             "agent_bucket": "1-10",
#             "percentile_benchmarks": {
#                 "25": 0,
#                 "50": 0,
#                 "75": 0
#             }
#         },
#         {
#             "value": 0,
#             "name": "canned_responses",
#             "segment": "SMB",
#             "agent_bucket": "1-10",
#             "percentile_benchmarks": {
#                 "25": 0,
#                 "50": 0,
#                 "75": 3
#             }
#         }
#       ],
#     .
#     .
#     .
# }

# Processed Structure
# {
#     "segment": "SMB",
#     "agent_bucket": "1-10",
#     "features": [
#         {
#             "value": 3,
#             "name": "round_robin",
#             "percentile_benchmarks": {
#                 "25": 0,
#                 "50": 0,
#                 "75": 1
#             }
#         },
#         {
#             "value": 6,
#             "name": "canned_responses",
#             "percentile_benchmarks": {
#                 "25": 0,
#                 "50": 1,
#                 "75": 5
#             }
#         },
#         .
#         .
#         .
#     ]
# }
class ExplorePlan::ProcessSourceFile
  def initialize(source:)
    @source = source
    @thp_account_ids = []
  end

  def call
    process_source
    set_try_higher_plan_accounts
    set_etag
  end

  def process_source
    parsed_source.each do |account_id, recommendations|
      processed_recommendations = process_recommendations(recommendations)
      try_higher_plan_category?(processed_recommendations) ? add_try_higher_plan_account(account_id) : set_feature_recommendations(account_id, processed_recommendations)
    end
  end

  private

  def process_recommendations(recommendations)
    processed_result = recommendations.first.slice('segment', 'agent_bucket', 'account_category')
    processed_result[:features] = recommendations.map { |feature| feature.slice('value', 'name', 'percentile_benchmarks') }
    processed_result
  end

  def etag
    @source.etag
  end

  def parsed_source
    @_parsed_source ||= Yajl::Parser.parse(ExplorePlan.source_body)
  end

  def redis_key(account_id)
    Redis::RedisKeys::EXPLORE_PLAN_FEATURE_RECOMMENDATIONS % {account_id: account_id}
  end

  def try_higher_plan_category?(recommendations)
    ExplorePlan::TRY_HIGHER_PLAN_CATEGORY.include?(recommendations['account_category'])
  end

  def add_try_higher_plan_account(account_id)
    @thp_account_ids << account_id
  end

  def set_feature_recommendations(account_id, recommendations)
    key = redis_key(account_id)
    BaseRedis.set_key_and_expiry(key, recommendations.to_json, 2.months.seconds.to_i)
  end

  def set_try_higher_plan_accounts
    BaseRedis.sadd(Redis::RedisKeys::TRY_HIGHER_PLAN_ACCOUNT_IDS, @thp_account_ids, 2.months.seconds.to_i) if @thp_account_ids.present?
  end

  def set_etag
    BaseRedis.set_key(Redis::RedisKeys::EXPLORE_PLAN_SOURCE_FILE_ETAG, etag)
  end
end
