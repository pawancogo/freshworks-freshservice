require_relative '../../test_helper'
Dir.glob("#{Rails.root}/components/problem/app/controllers/problem/problem_notes_controller.rb") { |file| require file }
class Problem::ProblemNotesControllerTest < Problem::TestCase
  include PCRNoteTestHelper
  include Itil::ProblemHelper
  include JsonPattern
  include AttachmentHelper

  def setup
    super
    note
  end

  def teardown
  end

  def wrap_cname(params)
    {problem_note: params }
  end

  def note
    @note ||= create_problem_note(user_id: @agent.id, problem_id: create_problem.id)
  end

  def update_problem_note_params
    body = Faker::Lorem.paragraph
    params_hash = {body: body}
    params_hash
    params_hash
  end

  def create_note_params
    body = Faker::Lorem.paragraph
    notify_emails = [Faker::Internet.email]
    params_hash = { notify_emails: notify_emails, body: body}
    params_hash
  end

  def test_show
    note_obj = @note
    get :show, controller_params(id: note_obj.id, problem_id: problem_display_id(note_obj), type: "itil_problems")
    assert_response 200
  end

  def test_show_object_not_present
    note_obj = @note
    get :show, controller_params(id: 999, problem_id: problem_display_id(note_obj), type: "itil_problems")
    assert_response 404
  end

  def test_create
    note_obj = @note
    params = create_note_params
    params = params.merge!(problem_id: problem_display_id(note_obj), type: "itil_problems")
    post :create, construct_params(params)
    result = parse_response(@response.body)
    assert_response 201
  end

  def test_destroy_invalid_id
    note_obj = @note
    delete :destroy, construct_params(id: '78798', problem_id: problem_display_id(note_obj), type: "itil_problems")
    assert_response 404
  end

  def test_destroy_problem_note
    note_obj = create_problem_note(user_id: @agent.id, problem_id: create_problem.id)
    delete :destroy, construct_params(id: note_obj.id, problem_id: problem_display_id(note_obj), type: "itil_problems")
    assert_response 204
  end

  def test_update_empty_params
    note_obj = @note
    params_hash = {}
    put :update, construct_params({ id: note_obj.id, problem_id: problem_display_id(note_obj), type: "itil_problems" }, params_hash)
    assert_response 400
  end

  def test_update_extra_params_invalid
    note_obj = @note
    params_hash = update_problem_note_params
    params_hash = params_hash.merge!(id: note_obj.id, problem_id: problem_display_id(note_obj), type: "itil_problems", junk: 'test')
    put :update, construct_params(params_hash)
    assert_response 400
    match_json([bad_request_error_pattern('junk', :invalid_field)])
  end

  def test_update_with_invalid_attachment_params_format
    note_obj = @note
    params = {'attachments' => [1, 2], id: note_obj.id, problem_id: problem_display_id(note_obj), type: "itil_problems"}
    put :update, construct_params( params)
    assert_response 400
    match_json([bad_request_error_pattern('attachments', :invalid_field, message: 'Unexpected/invalid field in request')])
  end

  def test_create_with_invalid_field
    note_obj = @note
    params = {"test123":"test", id: note_obj.id, problem_id: problem_display_id(note_obj), type: "itil_problems"}
    post :create, construct_params(params)
    assert_response 400
  end

  def test_update_with_invalid_field
    note_obj = @note
    params = {"test123":"test"}
    put :update, construct_params({id: note_obj.id, problem_id: problem_display_id(note_obj), type: "itil_problems"}, params)
    assert_response 400
  end

  def test_update_attachments_invalid_size
    n = @note
    file = fixture_file_upload('/attachment.txt', 'plain/text', :binary)
    params = update_problem_note_params
    params = params.merge!(id: n.id, problem_id: problem_display_id(n), type: "itil_problems", 'attachments' => [file])
    DataTypeValidator.any_instance.stubs(:valid_type?).returns(true)
    attachments = params["attachments"]
    attachments.stubs(:sum).returns(20_000_000)
    Itil::Note.any_instance.stubs(:attachments).returns(attachments)
    put :update, construct_params(params)
    DataTypeValidator.any_instance.unstub(:valid_type?)
    assert_response 400
    match_json([bad_request_error_pattern('attachments', :invalid_field, message: 'Unexpected/invalid field in request')])
  end

  def test_create_missing_params
    note_obj = @note
    post :create, construct_params({problem_id: problem_display_id(note_obj), type: "itil_problems" })
    assert_response 400
    match_json([bad_request_error_pattern('body', :datatype_mismatch, code: :missing_field, expected_data_type: String)])
  end

  def test_create_with_attachment
    note_obj = @note
    file = fixture_file_upload('attachment.txt', 'plain/text', :binary)
    file2 = fixture_file_upload('image33kb.jpg', 'image/jpg')
    params = create_note_params
    params = params.merge!(problem_id: problem_display_id(note_obj), type: "itil_problems", 'attachments' => [file, file2])
    DataTypeValidator.any_instance.stubs(:valid_type?).returns(true)
    post :create, construct_params(params)
    DataTypeValidator.any_instance.unstub(:valid_type?)
    assert_response 201
    response = parse_response(@response.body)
    assert_equal Itil::Note.find_by(id: response['note']['id']).attachments.count, 2
  end

  def test_update_deleted
    n = create_problem_note(user_id: @agent.id, problem_id: create_problem.id)
    n.update_column(:deleted, true)
    params = update_problem_note_params
    params = params.merge!(id: n.id, problem_id: problem_display_id(n), type: "itil_problems")
    put :update, construct_params(params)
    assert_response 404
    n.update_column(:deleted, false)
  end

  def test_destroy_deleted
    n = create_problem_note(user_id: @agent.id, problem_id: create_problem.id)
    n.update_column(:deleted, true)
    delete :destroy, construct_params({id: n.id, problem_id: problem_display_id(n), type: "itil_problems"})
    assert_response 404
    n.update_column(:deleted, false)
  end

  def test_create_with_valid_attachment_extension
    whitelist_attachment_extension(['.txt'])
    note_obj = @note
    file = fixture_file_upload('attachment.txt', 'plain/text', :binary)
    params = create_note_params
    params = params.merge!(problem_id: problem_display_id(note_obj), type: 'itil_problems', attachments: [file])
    DataTypeValidator.any_instance.stubs(:valid_type?).returns(true)
    post :create, construct_params(params)
    assert_response 201
    response = parse_response(@response.body)
    assert_equal Itil::Note.find_by(id: response['note']['id']).attachments.count, 1
  ensure
    DataTypeValidator.any_instance.unstub(:valid_type?)
    clear_whitelist_attachment_extension
  end

  def test_create_with_invalid_attachment_extension
    whitelist_attachment_extension(['.pdf'])
    note_obj = @note
    file = fixture_file_upload('attachment.txt', 'plain/text', :binary)
    params = create_note_params
    params = params.merge!(problem_id: problem_display_id(note_obj), type: 'itil_problems', attachments: [file])
    DataTypeValidator.any_instance.stubs(:valid_type?).returns(true)
    post :create, construct_params(params)
    assert_response 400
    match_json([bad_request_error_pattern('attachments', 'is invalid', code: :invalid_value)])
  ensure
    DataTypeValidator.any_instance.unstub(:valid_type?)
    clear_whitelist_attachment_extension
  end

  private
  def problem_display_id note_obj
    problem_obj = note_obj.notable
    problem_obj.display_id
  end

end
