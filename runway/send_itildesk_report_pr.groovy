#!/usr/bin/env groovy
@Library('fs_jenkins_shared_library@v2.2.11')_
githubPersonalToken = ""
withCredentials([string(credentialsId: 'github-personal-token', variable: 'GITHUB_PERSONAL_TOKEN')]) {
  githubPersonalToken = GITHUB_PERSONAL_TOKEN
}
commit_id = params.COMMIT_ID
branch = params.BRANCH
pullNumber = params.PULL_NUMBER
commitStatuses = null
isAllDone = true
rspecBuildNumber = null
s3LogsBucketUrl = "https://fservice-test.s3.amazonaws.com/logs"
jobPath = "/home/jenkins/workspace/${JOB_NAME}"

node('master') {
  def response = httpRequest acceptType: 'APPLICATION_JSON', customHeaders: [[name: 'Authorization', value: "token $githubPersonalToken"]], contentType: 'TEXT_HTML', ignoreSslErrors: true, url: "https://api.github.com/repos/freshdesk/itildesk/commits/$commit_id/status"
  commitStatuses = readJSON text: response.content
  commitStatuses = commitStatuses['statuses']
  // check any status is pending
  commitStatuses.each { def commitStatus ->
    if(commitStatus['context'].equals('Rspec') && commitStatus['state'].equals('pending')) {
      isAllDone = false
    }
    if(commitStatus['context'].equals('Minitest') && commitStatus['state'].equals('pending')) {
      isAllDone = false
    }
  }
}

if(isAllDone) {
  node("spot_backend_new") {
    cleanWs()
    timestamps {
      commitStatuses.each { def commitStatus ->
        if(commitStatus['context'].equals('Rspec')) {
          rspecBuildNumber = commitStatus['target_url'].split("/")[5]
          copyArtifacts fingerprintArtifacts: true, projectName: "freshservice-rspec-pullrequest-pipeline", selector: specific(rspecBuildNumber)
        }
        if(commitStatus['context'].equals('Minitest')) {
          def buildNumber = commitStatus['target_url'].split("/")[5]
          copyArtifacts fingerprintArtifacts: true, projectName: "FRESHSERVICE_MINITEST_PULL_REQUEST_PIPELINE", selector: specific(buildNumber)
        }
      }
      def github = new Github(this, env.REPO_URL, githubPersonalToken)
      def new_changes = github.getChangesInPR(pullNumber,".rb", ['app/controllers', 'api', 'lib'])
      def rspecResults = readFile 'rspec_results.html'
      def minitestResults = readFile 'minitest_result.html'
      def subject = readFile 'rspec_subject.txt'
      def results = rspecResults + minitestResults
      docker.image(env.RSPEC_DOCKER_IMAGE).inside('--privileged') {
        sh """#!/bin/bash
          source /etc/profile.d/rvm.sh
          cd /home/jenkins/itildesk/
          git checkout -- .
          git pull >> console_logs.out 2>&1
          git checkout $branch
          rvm use 2.6.9
          unzip -o $jobPath/minitest_coverage_merge.zip
          unzip -o $jobPath/rspec_coverage_merge.zip
          cp -rf rspec_coverage_merge/*-resultset.json /home/jenkins/itildesk/coverage_merge/
          cp -rf /home/jenkins/itildesk/coverage_merge/*-resultset.json $jobPath
          gem install docile -v 1.3.5
          gem install json
          gem install simplecov -v 0.21.2
          gem install simplecov-csv -v 0.1.3
          gem install simplecov-rcov -v 0.2.3
          gem install simplecov-json -v 0.2.3
          gem install simplecov-html -v 0.12.3
          gem install yaml
          ruby test.rb "rspec_and_minitest"
          cp tmp/coverage_rspec_and_minitest/.resultset.json tmp/coverage_rspec_and_minitest/resultset.json
          cp -rf tmp/coverage_rspec_and_minitest $jobPath
          grep 'id="controllers"' tmp/coverage_rspec_and_minitest/index.html -A 5 | tail -1 | sed 's/ //g' > controller_coverage_results.txt
          cp -rf controller_coverage_results.txt $jobPath
        """

        if(new_changes != [:]) {
            def fileChanges = [:]
            def uncoverd_lines_content = ""
            def numberOfFiles = 0
            def numberOfLines = 0
            def fileNamesWithLineNumber = [:]
            def newChangesFileContent = ""
            new_changes.each { def fileName, def changedLines ->
                if(fileName.startsWith("app/controllers") || fileName.startsWith("api/") || fileName.startsWith("lib/")) {
                    newChangesFileContent += "${fileName} => ${changedLines.join(",")}\n"
                }
            }
            writeFile file: "pr_new_changes.txt", text: "$newChangesFileContent"
            sh """#!/bin/bash
                source /etc/profile.d/rvm.sh
                cd /home/jenkins/itildesk/
                aws s3 cp s3://fservice-test/covered_line_check.rb covered_line_check.rb
                gem install nokogiri -v 1.10.10
                gem install pry
                ruby covered_line_check.rb tmp/coverage_rspec_and_minitest/index.html $jobPath/pr_new_changes.txt > coverage_check_results.txt
                cat coverage_check_results.txt
                cp -rf coverage_check_results.txt $jobPath
            """
            def coverageCheckResults = readFile 'coverage_check_results.txt'
            coverageCheckResults = coverageCheckResults.trim()
            if(!coverageCheckResults.isEmpty()) {
                def linesContent = coverageCheckResults.split("\n")
                linesContent.each { def lineContent ->
                    echo "Testing"+lineContent+"Testing"
                    numberOfFiles = numberOfFiles + 1
                    numberOfLines = numberOfLines + lineContent.split(" => ")[1].split(", ").size()
                }
            }

            if(numberOfFiles != 0) {
                sh """#!/bin/bash
                    aws s3 cp $jobPath/coverage_check_results.txt s3://fservice-test/logs/NotCovered_${JOB_NAME}_${env.BUILD_NUMBER}.txt --storage-class STANDARD_IA
                """
                httpRequest httpMode: 'POST', requestBody: """{
                "state": "failure",
                "context": "Coverage for new changes",
                "description": "$numberOfLines lines are not covered in $numberOfFiles files",
                "target_url": "$s3LogsBucketUrl/NotCovered_${JOB_NAME}_${env.BUILD_NUMBER}.txt"
                }""",acceptType: 'APPLICATION_JSON', customHeaders: [[name: 'Authorization', value: "token $githubPersonalToken"]], contentType: 'TEXT_HTML', url: "https://api.github.com/repos/freshdesk/itildesk/statuses/${commit_id}"
            } else {
                httpRequest httpMode: 'POST', requestBody: """{
                "state": "success",
                "context": "Coverage for new changes",
                "description": "New lines are covered"
                }""",acceptType: 'APPLICATION_JSON', customHeaders: [[name: 'Authorization', value: "token $githubPersonalToken"]], contentType: 'TEXT_HTML', url: "https://api.github.com/repos/freshdesk/itildesk/statuses/${commit_id}"
            }
        } else {
            httpRequest httpMode: 'POST', requestBody: """{
                "state": "success",
                "context": "Coverage for new changes",
                "description": "No rb file changes"
                }""",acceptType: 'APPLICATION_JSON', customHeaders: [[name: 'Authorization', value: "token $githubPersonalToken"]], contentType: 'TEXT_HTML', url: "https://api.github.com/repos/freshdesk/itildesk/statuses/${commit_id}"
        }
      }
      archiveArtifacts artifacts: 'coverage_rspec_and_minitest/.resultset.json,coverage_rspec_and_minitest/results.json'
      publishHTML([allowMissing: false, alwaysLinkToLastBuild: true, keepAll: true, reportDir: 'coverage_rspec_and_minitest', reportFiles: 'index.html', reportName: 'Rspec & Minitest coverage', reportTitles: ''])

      def coverage = readFile("controller_coverage_results.txt").trim().replace("%","")
      echo "COVERAGE   ::: ${coverage}"
      if(Float.valueOf(coverage) < Float.valueOf(env.RSPEC_COVERAGE.trim())) {
        currentBuild.result = "UNSTABLE"
      }
      def gitLabels = github.get_labels(pullNumber)
      if(Float.valueOf(coverage) < Float.valueOf(env.RSPEC_COVERAGE.trim())) {
        if(!gitLabels.contains('COVERAGE_DROPPED')) {
          gitLabels << 'COVERAGE_DROPPED'
          github.replace_all_labels(pullNumber, gitLabels)
        }
      } else {
        if(gitLabels.contains('COVERAGE_DROPPED')) {
          github.remove_label(pullNumber, 'COVERAGE_DROPPED')
        }
      }

      results += "<br><b> Rspec + Minitest Coverage:</b> <a href='$env.BUILD_URL/Rspec_20_26_20Minitest_20coverage/'>here</a><br>"
      subject = "Coverage Report: ${coverage}% , " + subject
      def emailTo = params.EMAIL_TO
      emailext body: results, mimeType: 'text/html', replyTo: emailTo, subject: subject, to: emailTo
      build job: "itildesk_sonarqube_pipeline", parameters: [
                string(name: 'pr_id', value: pullNumber),
                string(name: 'send_report_build_id', value: env.BUILD_NUMBER),
                string(name: 'branch', value: branch)],
                propagate: false, wait: false
    }
  }
}
