// Single pipeline for both apps. Run it as a Multibranch Pipeline job; a GitHub webhook
// fires it on every push/merge. Deploys happen ONLY for new commits on main (a direct push
// or a merged PR). Other branches, PR builds and manual "Build Now" runs do not deploy.
// Only the part (backend/frontend) whose files changed is built and deployed.
pipeline {
  agent any

  options {
    disableConcurrentBuilds()
    timeout(time: 30, unit: 'MINUTES')
    buildDiscarder(logRotator(numToKeepStr: '10'))
  }

  environment {
    PATH         = "/usr/local/bin:${env.PATH}"
    APP_ROOT     = '/var/www/neo'
    BACKEND_DIR  = '/var/www/neo/backend'
    FRONTEND_DIR = '/var/www/neo/frontend'
    // Use the same pm2 process list as the ubuntu login shell and the boot-time pm2 service.
    PM2_HOME     = '/home/ubuntu/.pm2'
    // Stop Jenkins from killing the pm2 daemon when the build finishes.
    JENKINS_NODE_COOKIE = 'dontKillMe'
  }

  stages {
    stage('Backend: build') {
      when {
        branch 'main'              // never deploy from other branches or PR builds
        not { changeRequest() }
        anyOf {
          changeset 'backend/**'; changeset 'Jenkinsfile'; changeset 'deploy/**'
        }
      }
      steps {
        dir('backend') {
          sh 'node -v && npm -v'
          sh 'npm ci'
          sh 'npm run build'   // runs eslint (prebuild) then babel -> dist/
        }
      }
    }

    stage('Backend: deploy') {
      when {
        branch 'main'              // never deploy from other branches or PR builds
        not { changeRequest() }
        anyOf {
          changeset 'backend/**'; changeset 'Jenkinsfile'; changeset 'deploy/**'
        }
      }
      steps {
        sh '''
          set -e
          mkdir -p "$BACKEND_DIR/uploads"
          rsync -a --delete backend/dist/ "$BACKEND_DIR/dist/"
          cp backend/package.json backend/package-lock.json "$BACKEND_DIR/"
          cp deploy/ecosystem.config.js "$APP_ROOT/ecosystem.config.js"
          cd "$BACKEND_DIR"
          npm ci --only=production
          cd "$APP_ROOT"
          pm2 startOrReload ecosystem.config.js --only neo-backend --update-env
          pm2 save
        '''
      }
    }

    stage('Backend: health check') {
      when {
        branch 'main'              // never deploy from other branches or PR builds
        not { changeRequest() }
        anyOf {
          changeset 'backend/**'; changeset 'Jenkinsfile'; changeset 'deploy/**'
        }
      }
      steps {
        // Any HTTP response (even 404) means the process is up and listening.
        sh '''
          for i in 1 2 3 4 5 6 7 8 9 10; do
            if curl -s -o /dev/null http://127.0.0.1:5000/; then echo "backend is up"; exit 0; fi
            sleep 3
          done
          echo "backend did not come up"; pm2 logs neo-backend --lines 40 --nostream; exit 1
        '''
      }
    }

    stage('Frontend: build') {
      when {
        branch 'main'              // never deploy from other branches or PR builds
        not { changeRequest() }
        anyOf {
          changeset 'frontend/**'; changeset 'Jenkinsfile'
        }
      }
      steps {
        withCredentials([
          string(credentialsId: 'neo-api-url',     variable: 'API_URL'),
          string(credentialsId: 'neo-facebook-id', variable: 'FACEBOOK_ID')
        ]) {
          dir('frontend') {
            // src/environments is gitignored, so generate it here.
            sh '''
              mkdir -p src/environments
              for f in environment.ts environment.prod.ts; do
                cat > src/environments/$f <<EOF
export const environment = {
  production: true,
  apiUrl: '${API_URL}',
  facebookId: '${FACEBOOK_ID}'
};
EOF
              done
            '''
            sh 'npm ci'
            sh 'npx ng build --prod'
          }
        }
      }
    }

    stage('Frontend: deploy') {
      when {
        branch 'main'              // never deploy from other branches or PR builds
        not { changeRequest() }
        anyOf {
          changeset 'frontend/**'; changeset 'Jenkinsfile'
        }
      }
      steps {
        sh '''
          set -e
          mkdir -p "$FRONTEND_DIR"
          rsync -a --delete frontend/dist/frontend/ "$FRONTEND_DIR/"
        '''
      }
    }
  }

  post {
    success { echo 'Deployment finished.' }
    failure { echo 'Deployment failed. Check the stage logs above.' }
  }
}
