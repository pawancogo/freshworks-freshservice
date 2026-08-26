require_relative '../../spec_helper'

describe Itil::ProblemArticle do
	include Itil::ProblemHelper
	include SolutionsHelper

	describe "activites" do 
		
		@supported_actions = {
			:initial => true,
			:destroyed => true
		}

		let(:description) { 
			{ 
				:initial => 'itil.activities.problem_article.new_article.long',
				:destroyed => 'itil.activities.problem_article.deleted.long'
			}
		}

		let(:notable) { create_problem } 

		subject { 
			notable.problem_articles.build(
				article_id: create_article(
					:title => Faker::Lorem.sentence(word_count: 4), 
					:description => Faker::Lorem.sentence(word_count: 10),
                	:folder_id => 1, 
                	:user_id => @agent.id, 
                	:art_type => 2), 
				account_id: @account.id) 
		}

		before(:each) { notable.requester.make_current }

		it_should_behave_like :ActivitiesSpecs, @supported_actions

	end

end