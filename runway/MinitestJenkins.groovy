#!/usr/bin/env groovy
@Library('fs_jenkins_shared_library@v2.2.12')_
githubPersonalToken = ""
withCredentials([string(credentialsId: 'github-personal-token', variable: 'GITHUB_PERSONAL_TOKEN')]) {
  githubPersonalToken = GITHUB_PERSONAL_TOKEN
}
github = new Github(this, env.REPO_URL, githubPersonalToken)
custom_stages = StagesList(github)
github.add_status(["state" : "pending", "context": "Coverage for new changes", "description" : "Result will be updated after mintest and rspec run", "target_url" : ""])
custom_stages.invoke("PR job" ,[ body : {
  timestamps {
    timeout(time: 120, unit: 'MINUTES') {
      node("itildesk_ci_minitest") {
        cleanWs()
        def minitestRunDetails = custom_stages.run_minitest()
        build job: "UPDATE-MINITEST-RESULT-IN-FRESHRELEASE", parameters: [
          string(name: 'PR_TITLE', value: env.ghprbPullTitle),
          string(name: 'BUILD_NUMBER', value: env.BUILD_NUMBER),
          string(name: 'MINITEST_NEW_ERRORS', value: minitestRunDetails[0].toString()),
          string(name: 'MINITEST_TESTS', value: minitestRunDetails[1].toString()),
          string(name: 'MINITEST_ASSERTIONS', value: minitestRunDetails[2].toString()),
          string(name: 'MINITEST_FAILURES', value: (minitestRunDetails[3] + minitestRunDetails[4]).toString()),
          string(name: 'MINITEST_SKIPS', value: minitestRunDetails[5].toString())
        ], propagate: false, wait: false
        def emailTo = params.EMAIL_TO + ","
        emailTo += (env.ghprbActualCommitAuthorEmail == "") ? env.ghprbTriggerAuthorEmail : env.ghprbActualCommitAuthorEmail
        emailTo += "," + github.getReviewersEmails(env.ghprbPullId)
        def emails = emailTo.split(",").collect()
        emails = emails.unique()
        emailTo = emails.join(",")
        build job: "SEND_ITILDESK_REPORT_PR", parameters: [
          string(name: 'COMMIT_ID', value: env.ghprbActualCommit),
          string(name: 'BRANCH', value: env.ghprbSourceBranch),
          string(name: 'EMAIL_TO', value: emailTo),
          string(name: 'PULL_NUMBER', value: env.ghprbPullId)
        ], propagate: false, wait: false
      }
    }
  }
}, onException: {
  if(manager.logContains('hudson.remoting.ChannelClosedException') || manager.logContains(".* was deleted; cancelling node body.*")) {
    httpRequest httpMode: 'POST', requestBody: '{"body":"rerun minitest"}' ,acceptType: 'APPLICATION_JSON',customHeaders: [[name: 'Authorization', value: "token $githubPersonalToken"]], contentType: 'APPLICATION_JSON', url: env.REPO_URL+"issues/$env.ghprbPullId/comments"
    slackSend channel: 'C0471EWUVLL', color: 'danger',message: "Build <${currentBuild.absoluteUrl}|${currentBuild.number}> in ${currentBuild.projectName} replayed because of agent node deleted error for this PR <https://github.com/freshdesk/itildesk/pulls/${env.ghprbPullId}|${env.ghprbPullId}>."
  } else {
    github.add_status(["state" : "failure", "context": "Coverage for new changes", "description" : "Minitest has failed, Check the console of Minitest build", "target_url" : "${env.BUILD_URL}"])
    slackSend channel: 'C0471EWUVLL', color: 'danger',message: "Build <${currentBuild.absoluteUrl}|${currentBuild.number}> in ${currentBuild.projectName} has failed for this PR <https://github.com/freshdesk/itildesk/pulls/${env.ghprbPullId}|${env.ghprbPullId}>. Check the console output."
  }
  custom_stages.sendStoppedReport()
}])
