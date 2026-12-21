// Docker pipeline. Run as a Multibranch Pipeline; the GitHub webhook fires it on every push/merge.
// Deploys happen ONLY for new commits on main (a direct push or a merged PR).
// Only the part (backend/frontend) whose files changed is built and deployed.
// The previous PM2 pipeline is kept in Jenkinsfile.pm2.
pipeline {
  agent any

  options {
    disableConcurrentBuilds()
    timeout(time: 40, unit: 'MINUTES')
    buildDiscarder(logRotator(numToKeepStr: '10'))
  }

  environment {
    COMPOSE_PROJECT_NAME = 'neo'   // same project name from every workspace, so no duplicate containers
  }

  stages {
    stage('Prepare') {
      when { branch 'main'; not { changeRequest() } }
      steps {
        script {
          // Image tag = short git SHA, so every deploy is traceable and can be rolled back to.
          env.IMAGE_TAG = sh(returnStdout: true, script: 'git rev-parse --short=7 HEAD').trim()
        }
        sh 'docker --version && docker compose version'
        echo "Image tag: ${env.IMAGE_TAG}"
      }
    }

    stage('Backend: build image') {
      when {
        branch 'main'
        not { changeRequest() }
        anyOf {
          changeset 'backend/**'; changeset 'docker-compose.yml'; changeset 'Jenkinsfile'
        }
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
        anyOf {
          changeset 'backend/**'; changeset 'docker-compose.yml'; changeset 'Jenkinsfile'
        }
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
        anyOf {
          changeset 'backend/**'; changeset 'docker-compose.yml'; changeset 'Jenkinsfile'
        }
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
        anyOf {
          changeset 'frontend/**'; changeset 'docker-compose.yml'; changeset 'Jenkinsfile'
        }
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
        anyOf {
          changeset 'frontend/**'; changeset 'docker-compose.yml'; changeset 'Jenkinsfile'
        }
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
        // Only the main branch deploys, so only main cleans up.
        if (env.BRANCH_NAME == 'main') {
          echo 'Deployment finished.'
          // Remove unused images older than 7 days. Recent tags stay available for rollback.
          sh 'docker image prune -af --filter "until=168h" || true'
          sh 'docker builder prune -f --filter "until=168h" || true'
        } else {
          echo "Branch ${env.BRANCH_NAME}: nothing deployed (deploys run only from main)."
        }
      }
    }
    failure { echo 'Deployment failed. Check the stage logs above.' }
  }
}
