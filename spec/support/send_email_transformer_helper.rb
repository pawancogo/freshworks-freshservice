# frozen_string_literal: false

module SendEmailTransformerHelper
  def construct_act_hash(email_to: {}, email_cc: {}, email_bcc: {})
    {
      name:'send_email_to',
      email_to: email_to,
      email_cc: email_cc,
      email_bcc: email_bcc,
      email_subject: Faker::Lorem.sentence(word_count: 1),
      email_body: Faker::Lorem.sentence(word_count: 1)
    }
  end

  def construct_act_hash_email_to_as_string(email_to: '', email_cc: {}, email_bcc: {})
    {
      name:'send_email_to',
      email_to: email_to,
      email_cc: email_cc,
      email_bcc: email_bcc,
      email_subject: Faker::Lorem.sentence(word_count: 1),
      email_body: Faker::Lorem.sentence(word_count: 1)
    }
  end

  def construct_email_hash(user_ids: [], rg_list: [], sr_lookup_fields: {}, external_emails: [], cab: [], lookup_data: [], ag_list: [])
    {
      user: user_ids,
      rg_list: rg_list,
      sr_lookup_fields: sr_lookup_fields,
      external_emails: external_emails,
      cab: cab,
      lookup_data: lookup_data,
      ag_list: ag_list
    }.as_json
  end
end
