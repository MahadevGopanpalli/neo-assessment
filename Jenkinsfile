// Docker pipeline with a MANUAL trigger. Deploys happen only when someone clicks
// "Build with Parameters" on the main branch. Pushes, merges and PR builds never deploy.
// Choose what to deploy with the DEPLOY_BACKEND / DEPLOY_FRONTEND checkboxes.
// The previous automatic PM2 pipeline is kept in Jenkinsfile.pm2.
pipeline {
  agent any

  options {
    disableConcurrentBuilds()
    timeout(time: 40, unit: 'MINUTES')
    buildDiscarder(logRotator(numToKeepStr: '10'))
  }

  parameters {
    booleanParam(name: 'DEPLOY_BACKEND',  defaultValue: true, description: 'Build and deploy the backend image')
    booleanParam(name: 'DEPLOY_FRONTEND', defaultValue: true, description: 'Build and deploy the frontend image')
  }

  environment {
    COMPOSE_PROJECT_NAME = 'neo'   // same project name from every workspace, so no duplicate containers
  }

  stages {
    stage('Prepare') {
      when {
        branch 'main'
        not { changeRequest() }
        triggeredBy 'UserIdCause'     // manual start only
      }
      steps {
        script {
          // Image tag = short git SHA, so every deploy is traceable and can be rolled back to.
          env.IMAGE_TAG = sh(returnStdout: true, script: 'git rev-parse --short=7 HEAD').trim()
        }
        sh 'docker --version && docker compose version'
        echo "Deploying commit ${env.IMAGE_TAG} (backend=${params.DEPLOY_BACKEND}, frontend=${params.DEPLOY_FRONTEND})"
      }
    }

    stage('Backend: build image') {
      when {
        branch 'main'
        not { changeRequest() }
        triggeredBy 'UserIdCause'
        expression { params.DEPLOY_BACKEND }
      }
      steps {
        // The Dockerfile runs lint + babel build inside the image build.
        sh '''
          BACKEND_TAG=$IMAGE_TAG docker compose build backend
          docker tag neo-backend:$IMAGE_TAG neo-backend:latest
        '''
      }
    }

    stage('Backend: deploy') {
      when {
        branch 'main'
        not { changeRequest() }
        triggeredBy 'UserIdCause'
        expression { params.DEPLOY_BACKEND }
      }
      steps {
        sh '''
          mkdir -p /var/www/neo/backend/uploads
          BACKEND_TAG=$IMAGE_TAG docker compose up -d --no-deps backend
        '''
      }
    }

    stage('Backend: health check') {
      when {
        branch 'main'
        not { changeRequest() }
        triggeredBy 'UserIdCause'
        expression { params.DEPLOY_BACKEND }
      }
      steps {
        // /health returns 200 only when MongoDB is connected.
        sh '''
          for i in $(seq 1 20); do
            if curl -sf http://127.0.0.1:5000/health; then echo; echo "backend is healthy"; exit 0; fi
            sleep 3
          done
          echo "backend did not become healthy"
          docker compose logs --tail 60 backend
          exit 1
        '''
      }
    }

    stage('Frontend: build image') {
      when {
        branch 'main'
        not { changeRequest() }
        triggeredBy 'UserIdCause'
        expression { params.DEPLOY_FRONTEND }
      }
      steps {
        withCredentials([
          string(credentialsId: 'neo-api-url',     variable: 'API_URL'),
          string(credentialsId: 'neo-facebook-id', variable: 'FACEBOOK_ID')
        ]) {
          sh '''
            FRONTEND_TAG=$IMAGE_TAG docker compose build frontend
            docker tag neo-frontend:$IMAGE_TAG neo-frontend:latest
          '''
        }
      }
    }

    stage('Frontend: deploy') {
      when {
        branch 'main'
        not { changeRequest() }
        triggeredBy 'UserIdCause'
        expression { params.DEPLOY_FRONTEND }
      }
      steps {
        sh '''
          FRONTEND_TAG=$IMAGE_TAG docker compose up -d --no-deps frontend
          for i in $(seq 1 10); do
            if curl -sf -o /dev/null http://127.0.0.1:8081/; then echo "frontend is up"; exit 0; fi
            sleep 2
          done
          echo "frontend did not come up"
          docker compose logs --tail 40 frontend
          exit 1
        '''
      }
    }
  }

  post {
    success {
      script {
        if (env.BRANCH_NAME == 'main' && env.IMAGE_TAG) {
          echo 'Deployment finished.'
          // Remove unused images older than 7 days. Recent tags stay available for rollback.
          sh 'docker image prune -af --filter "until=168h" || true'
          sh 'docker builder prune -f --filter "until=168h" || true'
        } else {
          echo 'Nothing deployed. Deploys run only from a manual build on main.'
        }
      }
    }
    failure { echo 'Deployment failed. Check the stage logs above.' }
  }
}
