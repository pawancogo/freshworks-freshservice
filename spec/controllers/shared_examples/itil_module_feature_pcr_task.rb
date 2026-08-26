# frozen_string_literal: true

shared_examples_for :itil_module_feature_pcr_task do
  context 'with feature' do

    it 'test_create_tasks' do
      params = {title: Faker::Lorem.name, description: Faker::Lorem.paragraph}
      allow_any_instance_of(Account).to receive(:features_included?).and_return(true)
      allow_any_instance_of(User).to receive(:privilege?).and_return(true)
      post(:create, params: construct_params({ type: "itil_#{module_name.pluralize}",  "#{module_name}_id": obj.display_id}, params)[:params])
      expect(response).to have_http_status(201), -> { "status=#{response.status} body=#{response.body}" }
    end

    it('create task with valid params having emoji in title') do
      params = { title: 'Valid Title 😄with 4-byte emoji', description: 'Valid note' }
      allow_any_instance_of(Account).to receive(:features_included?).and_return(true)
      allow_any_instance_of(User).to receive(:privilege?).and_return(true)
      post(:create, params: construct_params({ type: "itil_#{module_name.pluralize}",  "#{module_name}_id": obj.display_id}, params)[:params])
      expect(response).to have_http_status(201), -> { "status=#{response.status} body=#{response.body}" }
    end

    it('create task with valid params having emoji in note') do
      params = { title: 'Valid Title', description: 'Valid Description 😄 with 4-byte emoji' }
      allow_any_instance_of(Account).to receive(:features_included?).and_return(true)
      allow_any_instance_of(User).to receive(:privilege?).and_return(true)
      post(:create, params: construct_params({ type: "itil_#{module_name.pluralize}",  "#{module_name}_id": obj.display_id}, params)[:params])
      expect(response).to have_http_status(201), -> { "status=#{response.status} body=#{response.body}" }
    end

    it 'create task with valid params having emoji in title and note' do
      params = {title: 'Valid title 🐼with 4-byte emoji', description: 'Valid note 🏆 with 4-byte emoji'}
      allow_any_instance_of(Account).to receive(:features_included?).and_return(true)
      allow_any_instance_of(User).to receive(:privilege?).and_return(true)
      post(:create, params: construct_params({ type: "itil_#{module_name.pluralize}",  "#{module_name}_id": obj.display_id}, params)[:params])
      expect(response).to have_http_status(201), -> { "status=#{response.status} body=#{response.body}" }
    end

    it 'test_update_tasks' do
      params_hash = {description: Faker::Lorem.paragraph}
      task_obj = obj.itil_tasks.first
      allow_any_instance_of(User).to receive(:privilege?).and_return(true)
      allow_any_instance_of(Account).to receive(:features_included?).and_return(true)
      put(:update, params: construct_params({ id: task_obj.display_id, type: "itil_#{module_name.pluralize}", "#{module_name}_id": obj.display_id }, params_hash)[:params])
      expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
      result = parse_response(@response.body)
      expect(result['task']['description']).to eq(params_hash[:description])
    end

    it('update task with valid params having emoji in title') do
      params_hash = { title: 'Valid title 🐼 with 4-byte emoji' }
      task_obj = obj.itil_tasks.first
      allow_any_instance_of(User).to receive(:privilege?).and_return(true)
      allow_any_instance_of(Account).to receive(:features_included?).and_return(true)
      put(:update, params: construct_params({ id: task_obj.display_id, type: "itil_#{module_name.pluralize}", "#{module_name}_id": obj.display_id }, params_hash)[:params])
      expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
      result = parse_response(@response.body)
      expect(result['task']['title']).to eq(params_hash[:title])
    end

    it('update task with valid params having emoji in note') do
      params_hash = { description: 'Valid note 🚀 with 4-byte emoji' }
      task_obj = obj.itil_tasks.first
      allow_any_instance_of(User).to receive(:privilege?).and_return(true)
      allow_any_instance_of(Account).to receive(:features_included?).and_return(true)
      put(:update, params: construct_params({ id: task_obj.display_id, type: "itil_#{module_name.pluralize}", "#{module_name}_id": obj.display_id }, params_hash)[:params])
      result = parse_response(@response.body)
      expect(result['task']['description']).to eq(params_hash[:description])
    end

    it 'Update task with valid params having emoji in title and note' do
      params_hash = { title: 'Valid title 🐼 with 4-byte emoji', description: 'Valid note 🏆 with 4-byte emoji' }
      task_obj = obj.itil_tasks.first
      allow_any_instance_of(User).to receive(:privilege?).and_return(true)
      allow_any_instance_of(Account).to receive(:features_included?).and_return(true)
      put(:update, params: construct_params({ id: task_obj.display_id, type: "itil_#{module_name.pluralize}", "#{module_name}_id": obj.display_id }, params_hash)[:params])
      result = parse_response(@response.body)
      expect(result['task']['title']).to eq(params_hash[:title])
      expect(result['task']['description']).to eq(params_hash[:description])
    end

    it 'test_destroy_tasks' do
      allow_any_instance_of(User).to receive(:privilege?).and_return(true)
      allow_any_instance_of(Account).to receive(:features_included?).and_return(true)
      task_obj = obj.itil_tasks.first
      task_obj.update(deleted: false)
      delete(:destroy, params: construct_params({ id: task_obj.display_id, type: "itil_#{module_name.pluralize}", "#{module_name}_id": obj.display_id })[:params])
      expect(response).to have_http_status(204)
      expect(@response.body).to eq('')
    end
  end

  context 'without feature' do
    it 'test_should_not_create_tasks_without_itil_feature' do
      allow_any_instance_of(Account).to receive(:features_included?).and_return(false)
      params = {title: Faker::Lorem.name, description: Faker::Lorem.paragraph}
      post(:create, params: construct_params({ type: "itil_#{module_name.pluralize}", "#{module_name}_id": obj.display_id }, params)[:params])
      expect(response).to have_http_status(403)
    end

    it 'test_should_not_update_tasks_without_itil_feature' do
      allow_any_instance_of(Account).to receive(:features_included?).and_return(false)
      task_obj = obj.itil_tasks.first
      params = {description: Faker::Lorem.paragraph}
      put(:update, params: construct_params({ id: task_obj.display_id, type: "itil_#{module_name.pluralize}", "#{module_name}_id": obj.display_id }, params)[:params])
      expect(response).to have_http_status(403)
    end

    it 'test_should_not_destroy_tasks_without_itil_feature' do
      allow_any_instance_of(Account).to receive(:features_included?).and_return(false)
      task_obj = obj.itil_tasks.first
      delete(:destroy, params: construct_params({ id: task_obj.display_id, type: "itil_#{module_name.pluralize}", "#{module_name}_id": obj.display_id })[:params])
      expect(response).to have_http_status(403)
    end
  end
end
