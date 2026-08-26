pipeline {
    options { 
        skipDefaultCheckout()
        timestamps()
        timeout(time: 120, unit: 'MINUTES')
        buildDiscarder(logRotator(numToKeepStr: '60', daysToKeepStr: '5'))
    }
    parameters {
        string(name: 'BRANCH', defaultValue: '', description: '')
        string(name: 'FILE_PATHS', defaultValue: '', description: '<b>example for single file</b>: spec/controllers/admin/task_workflows_controller_spec.rb<br><b>example for multiple file</b>: spec/controllers/admin/task_workflows_controller_spec.rb spec/controllers/accounts_controller_spec.rb')
    }
    agent {
        kubernetes {
            inheritFrom 'itildesk-rspec'
            defaultContainer 'itildesk-rspec'
            label 'itildesk-rspec'
        }
    }
    stages {
        stage('Build') {
            steps {
                sh """#!/bin/bash
                    aws s3 cp s3://fservice-test/freshservicerunway_ssh_key ~/.ssh/id_rsa && chmod 400 ~/.ssh/id_rsa && ssh-keyscan github.com > /root/.ssh/known_hosts
	                source /etc/profile.d/rvm.sh
                    i=0
                    while((\$i < 3 ))
                    do
                        myvar=\$(service mysqld start)
                        echo \$myvar
                        if [[ \$myvar == *"OK"* ]]; then
                        echo "Mysql started"
                        break
                        fi
                        echo \$i
                        i=\$((i+1))
                    done
                    redis-server --daemonize yes
                    cd /home/jenkins/itildesk
                    git checkout -- .
                    git fetch origin ${params.BRANCH}
                    git checkout ${params.BRANCH}
	                aws s3 cp s3://fservice-test/setup_3_2.rb setup_3_2.rb
	                aws s3 cp s3://fservice-test/micro_service.yml config/micro_service.yml
                    aws s3 cp s3://fservice-test/log.properties log.properties
                    aws s3 cp s3://fservice-test/spec.opts spec/spec.opts
                    echo "--format RspecJunitFormatter --out reports/junit/report.xml" >> spec/spec.opts
                    echo "--format json --out reports/json/report.json" >> spec/spec.opts
                    ruby setup_3_2.rb
	                bundle check || bundle install >> console_logs.out 2>&1
                    if [ \$? -eq 0 ]; 
                    then 
                        echo "bundle installed successfully"; 
                    else
                        echo "bundle install is failed";
                        cat console_logs.out
                        exit 1; 
                    fi
	                bundle exec rake db:bootstrap RAILS_ENV=test CI=true SKIP_MOCK_FORMSERV=false >> console_logs.out 2>&1
                    if [ \$? -eq 0 ]; 
                    then 
                        echo "bootstrap is done"; 
                    else
                        echo "bootstrap is failed";
                        cat console_logs.out
                        exit 1; 
                    fi
                    rm console_logs.out
                    aws s3 cp s3://fservice-test/setup_3_2.sql setup_3_2.sql
                    mysql -u root < setup_3_2.sql
                    LOGGING_LEVEL=error CI=true RAILS_ENV=test rspec ${params.FILE_PATHS}
                """
            }
            post {
                always {
                    script {
                        sh """#!/bin/bash
                            cd /home/jenkins/itildesk
                            cp -rf tmp/coverage $WORKSPACE
                            #cp -rf log/test.log $WORKSPACE
                        """
                        publishHTML([allowMissing: false, alwaysLinkToLastBuild: true, keepAll: true, reportDir: 'coverage', reportFiles: 'index.html', reportName: 'Coverage', reportTitles: ''])
                        // archiveArtifacts 'test.log'
                    }
                }
            }
        }
    }
    post{
        always{
            script{
                cleanWs()
                dir("${env.WORKSPACE}@tmp") {
                    deleteDir()
                }
                dir("${env.WORKSPACE}@script") {
                    deleteDir()
                }
            }
        }
    }
}