#!/usr/bin/env groovy
source_branch = env.ghprbSourceBranch
target_branch = env.ghprbTargetBranch
pr_no = env.ghprbPullId

githubPersonalToken = ""
withCredentials([string(credentialsId: 'github-personal-token', variable: 'GITHUB_PERSONAL_TOKEN')]) {
  githubPersonalToken = GITHUB_PERSONAL_TOKEN
}

node("spot_backend_new") {
    docker.image(env.RSPEC_DOCKER_IMAGE).inside('--privileged') {
        stage("New_Routes_check") {
        try {
            sh """#!/bin/bash
                source /etc/profile.d/rvm.sh
                service mysqld start
                redis-server --daemonize yes
                cd /home/jenkins/itildesk
                git checkout -- .
                git pull >> console_logs.out 2>&1
                git checkout \$source_branch
                aws s3 cp s3://fservice-test/setup_new.rb setup_new.rb
                cp -rf /home/jenkins/micro_service.yml /home/jenkins/itildesk/config/micro_service.yml
                cp -rf /home/jenkins/log.properties /home/jenkins/itildesk/log.properties
                cp -rf /home/jenkins/spec.opts /home/jenkins/itildesk/spec/spec.opts
                rvm use 2.6.9
                ruby setup_new.rb
                echo "bundle install is running"
                bundle install >> console_logs.out 2>&1

                target_branch_routes=\$(bundle exec rake routes)
                echo "\${target_branch_routes}"> target_branch_routes.txt
                echo "\$target_branch_routes"
                cp target_branch_routes.txt /home/jenkins/workspace/${JOB_NAME}/

                git checkout \$target_branch
                source_branch_routes=\$(bundle exec rake routes)
                echo "\${source_branch_routes}"> source_branch_routes.txt
                echo "\$source_branch_routes"
                cp source_branch_routes.txt /home/jenkins/workspace/${JOB_NAME}/

                diff target_branch_routes.txt source_branch_routes.txt | grep '^>' | sed 's/^>\\ //' | cat > new_routes.txt
                cp new_routes.txt /home/jenkins/workspace/${JOB_NAME}/
            """

             def target_file = readFile('target_branch_routes.txt')
            
             def source_file = readFile('source_branch_routes.txt')
             
             def new_routes_file = readFile('new_routes.txt')
             echo "#### New Routes" +new_routes_file+"####"

             label = "Performance_Test_Required"
             repoURL = "https://api.github.com/repos/freshdesk/itildesk"

             if (new_routes_file?.trim())
             {
                echo "Adding label to the PR if not present"

                def response = httpRequest httpMode: 'GET', acceptType: 'APPLICATION_JSON', customHeaders: [[name: 'Authorization', value: "token $githubPersonalToken"]], contentType: 'APPLICATION_JSON', url: repoURL+"/issues/$pr_no/labels"
                def labelsHash = readJSON text: response.content;
                def label_names = []
                labelsHash.each { def label ->
                    label_names << label["name"]
                  }
                if (!label_names.contains(label))
                {
                  def response1 = httpRequest httpMode: 'POST', requestBody: '''{"labels": ["Performance_Test_Required"]}''', acceptType: 'APPLICATION_JSON', customHeaders: [[name: 'Authorization', value: "token $githubPersonalToken"]], contentType: 'APPLICATION_JSON', url: repoURL+"/issues/$pr_no/labels"
                  def json_response1 = readJSON text: response1.content
                  echo "Label added successfully"
                } 
                else {
                  echo "Label already present in the PR"
                }  
             }
             else{
                try {
                    def response2 = httpRequest httpMode: 'DELETE',acceptType: 'APPLICATION_JSON', customHeaders: [[name: 'Authorization', value: "token $githubPersonalToken"]], contentType: 'APPLICATION_JSON', url: repoURL+"/issues/$pr_no/labels/$label"
                    def json_response2 = readJSON text: response2.content
                     echo "Removed the label"
                }
                catch(e) {
                    echo "\$label is not present to delete"  
                }
             }
            
            } catch(Exception e) {
                currentBuild.result = "FAILED"
        }

        cleanWs()

     }

  }
}
