@Library('fs_jenkins_shared_library@fs_prestaging')_

pull_no = params.pr_no
source_branch = params.source_branch
if(params.action != null){
    reviewer_action=params.action.toLowerCase()
    reviewer_performed = params.reviewers_name
}
pull_title = params.pr_title
pull_owner = params.pr_owner 
target_branch = params.target_branch

pipeline {
  agent {
    kubernetes {
        inheritFrom 'inbound-agent'
    }
  }
  options { 
    timestamps()
    timeout(time: 30, unit: 'MINUTES')
    // Keep the 30 most recent builds and 2 days
    buildDiscarder(logRotator(numToKeepStr: '30', daysToKeepStr: '2'))
  }

  environment {
    GITHUB_PERSONAL_TOKEN = credentials('github-personal-token')
    FRESHRELEASE_TOKEN = credentials('freshrelease_api_token')
  }

  stages {
      stage("Reviewers Approval"){
          steps{
              getDiffFiles()
              getNeededDetails()
              script {
                details = [
                  jenkins: this,
                  githubPersonalToken: GITHUB_PERSONAL_TOKEN,
                  freshreleaseToken: FRESHRELEASE_TOKEN,
                  tech_lead_hash: tech_lead_hash,
                  branchName: source_branch,
                  pullNumber: pull_no,
                  prTitle: pull_title,
                  prOwner: pull_owner,
                  repoName: 'itildesk',
                  fileNames: fileNames,
                  reviewerAction: reviewer_action,
                  reviewerPerformed: reviewer_performed
                ]
                ValidatePrApprovals(details)
              }
          }
      }
  }  
}

def getDiffFiles() {
    script {
        def files = sh returnStdout: true, script: "git diff origin/$target_branch...origin/$source_branch --name-only"
        fileNames = Arrays.asList(files.split("\n"))
    }
}

def getNeededDetails(){
    script{
        tech_lead_hash = libraryResource 'squad_tech_lead.json'
        tech_lead_hash = readJSON text: tech_lead_hash
        echo("Got needed details")       
  }
}