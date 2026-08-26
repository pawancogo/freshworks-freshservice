require 'spec_helper'

RSpec.describe Project::TaskCommentsController do
  include Itil::ItilModuleHelper
  include APIAuthHelper

	setup :activate_authlogic

	before(:each) do
		login_admin
	end

	before_all do
		@account.features.project.create
		$project = create_project
		@task = create_itil_task({owner_id: @agent.id, taskable_type: 'Project', taskable_id: $project['id'],
				taskable_display_id: $project['display_id'], start_date: Time.zone.now + 1.day, due_date: Time.zone.now + 2.days})
		$task = @task.attributes
	end

	# before_all do
	# 	@project = create_project
	# 	@task = @project.itil_tasks.create(({:title => "project task #{Time.now.to_i}", :start_date => Date.today, :due_date => Date.today+ 30}))
	# end

# 	it "should create" do
# 		comment = "new comment #{Time.now.to_i}"
# 		post :create, :task_id => @task.id, :task_comment => {:comment => comment, :user_id => @agent.id}, :format => "json"
# 		result = parse_json(response)
# 		assigns[:comment].should be_an_instance_of TaskComment
# 		assigns[:comment].comment.should be_eql comment
# 		assigns[:comment].id.should_not be_nil
# 	end

# 	it "should render edit page" do
# 		comment = @task.comments.first
# 		get :edit, :id => comment.id, :task_id => @task.id
# 		result = parse_json(response)
# 		assigns[:comment].should be_an_instance_of TaskComment
# 	end

# 	it "should update" do
# 		task_comment = @task.comments.first
# 		comment = "updated comment #{Time.now.to_i}"
# 		put :update, :task_comment => {:comment => comment},:id => task_comment.id,:task_id => @task.id
# 		result = parse_json(response)
# 		assigns[:comment].should be_an_instance_of TaskComment
# 		task_comment.reload.comment.should be_eql comment
# 	end

# 	it "should show index" do
# 		get :index, :task_id => @task.id
# 		result = parse_json(response)
# 		assigns[:comments].size.should be_eql 1
# 	end

# 	it "should delete comment" do
# 		comment = @task.comments.first
# 		delete :destroy, :id => comment.id, :task_id => @task.id
# 		result = parse_json(response)
# 		@task.comments.find_by_id(comment.id).should be_nil
# 	end

end
