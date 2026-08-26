%w[note_helper.rb email_configs_helper.rb].each { |file| require "#{Rails.root}/spec/support/#{file}" }
module PCRNoteTestHelper
  include EmailConfigsHelper

  %w(problem change release).each do |module_name|
    define_method "create_#{module_name}_note" do |params={}|
      test_note = FactoryBot.build(:itil_note,
                                    :notable_id => params["#{module_name}_id".to_sym],
                                    :created_at => params[:created_at],
                                    :user_id => params[:user_id],
                                    :account_id => @account.id,
                                    :notable_type => "Itil::#{module_name.capitalize}",
                                    :body => params[:body],
                                    :body_html => params[:body])
      test_note.to_emails = params[:to_emails] if params[:to_emails]
      test_note.save
      test_note
    end

    define_method "#{module_name}_display_id" do |note_obj|
      notable_obj = note_obj.notable
      notable_obj.display_id
    end

    define_method "update_#{module_name}_note_params" do
      { body: Faker::Lorem.paragraph }
    end
  end

  def note_pattern(expected_output = {}, note)
    return nil unless expected_output[:body].present?
    {
        note:{
            id: note.id,
            description: body_html || note.body_html,
            user_id: expected_output[:user_id] || note.user_id,
            notify_emails: expected_output[:notify_emails] || note.to_emails,
            attachments: Array,
            created_at: %r{^\d\d\d\d[- \/.](0[1-9]|1[012])[- \/.](0[1-9]|[12][0-9]|3[01])T\d\d:\d\d:\d\dZ$},
            updated_at: %r{^\d\d\d\d[- \/.](0[1-9]|1[012])[- \/.](0[1-9]|[12][0-9]|3[01])T\d\d:\d\d:\d\dZ$}
        }
    }
  end

  def create_note_params
    body = Faker::Lorem.paragraph
    notify_emails = [Faker::Internet.email]
    { notify_emails: notify_emails, body: body }
  end
end
