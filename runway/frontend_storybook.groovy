pipeline {
  agent {
    docker {
      label 'freshservice_frontend'
      image '792634465463.dkr.ecr.us-east-1.amazonaws.com/freshservice/frontend'
      args '--privileged'
    }
  }
  
  options { 
    timestamps()
      timeout(time: 60, unit: 'MINUTES')
      buildDiscarder(logRotator(numToKeepStr: '30', daysToKeepStr: '2'))
      disableConcurrentBuilds abortPrevious: true
  }

  environment {
    FROALA_EDITOR_KEY = credentials('FROALA_EDITOR_KEY')
  }

  stages {
    stage('Run npm') {
      steps {
        sh """#!/bin/bash
          sudo -- sh -c "echo 127.0.0.1 localhost.freshservice-dev.com >> /etc/hosts"
          sudo -- sh -c "echo tmpfs      /dev/shm      tmpfs   defaults,size=4g   0   0  >> /etc/fstab"
          sudo mount -o remount /dev/shm
          df -k | grep shm
          ssh-keyscan -t rsa github.com >> ~/.ssh/known_hosts
          cd frontend
          source /root/.nvm/nvm.sh
          npm install --save uglify-js
          sed -i 's/\\/\\/@import/@import/g' app/styles/app-layout/_main.scss
          git diff app/styles/app-layout/_main.scss
          FROALA_EDITOR_KEY=$FROALA_EDITOR_KEY npm run build-storybook
          git clone git@github.com:${env.STORYBOOk_APP_GITHUB_ORG}/${env.STORYBOOk_APP_GITHUB_REPO}.git
          cd ${env.STORYBOOk_APP_GITHUB_REPO}
          rm -rf *
          cp -rf ../storybook-static/* .
          git add .
          git config --global user.email "${env.STORYBOOk_APP_GITHUB_USER_EMAIL}"
          git config --global user.name "${env.STORYBOOk_APP_GITHUB_USER_NAME}"
          git commit -m "pushed from this build ${env.BUILD_URL}"
          git push
        """
      }
    }
  }
}
