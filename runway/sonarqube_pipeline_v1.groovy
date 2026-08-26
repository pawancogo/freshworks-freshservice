pipeline {
    agent {
        kubernetes {
            inheritFrom 'freshservice-sonarqube'
            defaultContainer 'freshservice-sonarqube'
            label 'freshservice-sonarqube'
        }
    }

    options {
        skipDefaultCheckout()
        timestamps()
        timeout(time: 60, unit: 'MINUTES')
        buildDiscarder(logRotator(numToKeepStr: '15', daysToKeepStr: '5', artifactNumToKeepStr: '1'))
        disableConcurrentBuilds abortPrevious: true
    }

    parameters {
        string(name: 'BRANCH', defaultValue: 'prestaging', description: '')
    }

    environment {
        SONARQUBE_TOKEN = credentials('sonarqube_token')
    }

    stages {

        stage('Sonarqube Analysis for Branch') {
            when {
                expression {
                    env.CHANGE_BRANCH == null
                }
            }
            steps {
                script {
                    sh  """#!/bin/bash
                        aws s3 cp s3://fservice-test/freshservicerunway_ssh_key ~/.ssh/id_rsa && chmod 400 ~/.ssh/id_rsa && ssh-keyscan github.com > /root/.ssh/known_hosts
                        cd /home/jenkins/itildesk
                        git pull
                        git checkout ${params.BRANCH}
                        sonar-scanner -Dsonar.token=${SONARQUBE_TOKEN} -Dsonar.branch.name=${params.BRANCH}
                    """
                }
            }
        }

        stage('Sonarqube Analysis for PR') {
            when {
                expression {
                    env.CHANGE_BRANCH != null
                }
            }
            steps {
                script {
                    sh  """#!/bin/bash
                        aws s3 cp s3://fservice-test/freshservicerunway_ssh_key ~/.ssh/id_rsa && chmod 400 ~/.ssh/id_rsa && ssh-keyscan github.com > /root/.ssh/known_hosts
                        cd /home/jenkins/itildesk
                        git pull
                        git checkout ${env.CHANGE_BRANCH}
                        sonar-scanner -Dsonar.token=${SONARQUBE_TOKEN} -Dsonar.pullrequest.key=${env.CHANGE_ID} -Dsonar.pullrequest.branch=${env.CHANGE_BRANCH} -Dsonar.pullrequest.base=${env.CHANGE_TARGET}
                    """
                }
            }
        }
    }
    post {
        always {
            script {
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
