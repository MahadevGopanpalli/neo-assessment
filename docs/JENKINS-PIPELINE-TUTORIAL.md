# Learn Jenkins pipelines by building ours

We build the pipeline for this repo in 7 levels. Each level adds one concept and ends with a small Jenkinsfile you can run. The final result is the real `Jenkinsfile` in the repo root.

How to practice: create a branch (`git checkout -b learn-pipeline`), edit `Jenkinsfile`, push, and watch the build in Jenkins. Multibranch jobs build every branch, so your experiments never touch `main`. Our real pipeline only deploys on `main`, so on a practice branch use the examples below, which do not deploy.

---

## Level 0: The vocabulary

| Term | Meaning |
|---|---|
| Pipeline | The whole automated process, defined in a `Jenkinsfile` |
| Declarative syntax | The structured form starting with `pipeline { }`. We use this one. |
| Agent | Where the pipeline runs. `agent any` means any available machine. Ours is the EC2 itself. |
| Stage | A named phase (Build, Deploy). Each shows as a box in the Jenkins UI. |
| Step | One action inside a stage (`sh`, `echo`, `dir`) |
| Workspace | The folder where Jenkins checks out your repo for a build: `/var/lib/jenkins/workspace/<job>_main` |
| Multibranch job | One job that discovers branches and runs the Jenkinsfile of each |

---

## Level 1: The smallest pipeline

```groovy
pipeline {
  agent any
  stages {
    stage('Hello') {
      steps {
        echo 'Hello from Jenkins'
        sh 'whoami && pwd && ls'
      }
    }
  }
}
```

Run it. In the console output, check:
- `whoami` prints `ubuntu`. All commands run as that user, which is why `/var/www/neo` is owned by it.
- `pwd` is the workspace, and `ls` shows your repo files (`backend`, `frontend`, `Jenkinsfile`). Jenkins checked out the commit that triggered the build.

**Exercise:** add a second stage that runs `node -v` and `pm2 -v`. If one fails with "command not found", that is a PATH problem. Level 2 covers it.

---

## Level 2: Environment variables and `options`

```groovy
pipeline {
  agent any

  options {
    disableConcurrentBuilds()                     // two pushes in a row queue instead of colliding
    timeout(time: 30, unit: 'MINUTES')            // kill hung builds
    buildDiscarder(logRotator(numToKeepStr: '10')) // keep the last 10 builds, save disk
  }

  environment {
    PATH         = "/usr/local/bin:${env.PATH}"   // Node and pm2 live in /usr/local/bin
    APP_ROOT     = '/var/www/neo'
    BACKEND_DIR  = '/var/www/neo/backend'
  }

  stages {
    stage('Show env') {
      steps {
        sh 'echo "Deploying to $BACKEND_DIR"'
        echo "Branch: ${env.BRANCH_NAME}, build #${env.BUILD_NUMBER}"
      }
    }
  }
}
```

Two quoting rules cause most beginner bugs:
- In `sh '...'` with **single quotes**, `$BACKEND_DIR` is expanded by the **shell**.
- In `echo "..."` with **double quotes**, `${env.X}` is expanded by **Groovy** before anything runs.
- Never put secrets in double-quoted `sh "..."`. Groovy would interpolate them into the command, and Jenkins warns about it.

**Why `disableConcurrentBuilds` matters here:** both deploys write to the same folders and the same pm2 process. Parallel builds could corrupt a deploy.

---

## Level 3: Build the backend

```groovy
stage('Backend: build') {
  steps {
    dir('backend') {                 // run these steps inside ./backend
      sh 'node -v && npm -v'
      sh 'npm ci'                    // install exactly what package-lock.json says
      sh 'npm run build'             // package.json: prebuild = eslint, build = babel -> dist/
    }
  }
}
```

Key points:
- `dir('backend') { }` changes the working directory only for the steps inside it.
- `npm ci` vs `npm install`: `ci` deletes `node_modules`, requires the lockfile, never edits it. That makes builds repeatable, so we always use it in CI.
- Lint runs first via the npm `prebuild` hook. A lint error fails the build before deploying. That is your first quality gate.
- Any `sh` step that exits non-zero fails its stage and stops the pipeline. This is the core mechanic of CI.

**Exercise:** add an unused-variable error that ESLint treats as an error (or a syntax error) in `backend/src/index.js` on your practice branch, push, and watch the build stop at this stage. Fix it and push again.

---

## Level 4: Conditions with `when`

We have one repo and two apps. We do not want to rebuild and restart the backend when only the frontend changed.

```groovy
stage('Backend: build') {
  when {
    branch 'main'                                  // only on main
    anyOf {                                        // and only if one of these changed
      changeset 'backend/**'
      changeset 'Jenkinsfile'
      changeset 'deploy/**'
    }
  }
  steps { /* ... */ }
}
```

- Multiple conditions directly inside `when` are combined with AND. `anyOf` is OR. There is also `allOf` and `not`.
- `changeset` looks at the files changed in the commits since the **previous build** of that branch. First build of a branch: everything counts as changed.
- Limit: if a build fails, the next unrelated push does not retry that part. Re-run with Build Now.

**Exercise:** on a branch named `learn-pipeline`, change `branch 'main'` to `branch 'learn-pipeline'` temporarily, and change only a frontend file. Confirm backend stages show as skipped (grey) and frontend stages run.

---

## Level 5: Deploy with PM2

```groovy
stage('Backend: deploy') {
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
```

Step by step:
1. `set -e` makes the shell script stop at the first failing command. Without it, a failed `rsync` would be followed by a restart of broken code.
2. The build output (`dist/`) is **copied out of the workspace** into `/var/www/neo/backend`. The workspace is temporary and gets wiped. The deploy directory is permanent.
3. `rsync --delete` makes the target an exact mirror, removing files deleted from the source. It does not touch `.env` or `uploads/`, because those are outside `dist/`.
4. Production dependencies are installed in the deploy folder, since the running app needs `node_modules` next to it.
5. `pm2 startOrReload` starts the app the first time and reloads it afterwards. `--update-env` picks up env changes. `pm2 save` stores the process list so it survives a reboot.

Triple quotes `'''...'''` give a multi-line shell script. It runs as a single `sh` step.

---

## Level 6: Health check, so a bad deploy turns red

```groovy
stage('Backend: health check') {
  steps {
    sh '''
      for i in 1 2 3 4 5 6 7 8 9 10; do
        if curl -s -o /dev/null http://127.0.0.1:5000/; then echo "backend is up"; exit 0; fi
        sleep 3
      done
      echo "backend did not come up"; pm2 logs neo-backend --lines 40 --nostream; exit 1
    '''
  }
}
```

PM2 reporting "online" only means the process started. It can crash a second later (missing `.env`, bad DB URL). This stage polls the port for up to 30 seconds. If nothing answers, it prints the app logs into the Jenkins console and fails the build. Without it, a broken deploy would show a green build.

**Exercise:** rename a variable in `/var/www/neo/backend/.env` on the server so the app crashes at startup, rebuild, and read the logs the stage prints. Restore it afterwards.

---

## Level 7: Credentials and the frontend

```groovy
stage('Frontend: build') {
  steps {
    withCredentials([
      string(credentialsId: 'neo-api-url',     variable: 'API_URL'),
      string(credentialsId: 'neo-facebook-id', variable: 'FACEBOOK_ID')
    ]) {
      dir('frontend') {
        sh '''
          mkdir -p src/environments
          for f in environment.ts environment.prod.ts; do
            cat > src/environments/$f <<EOF
export const environment = { production: true, apiUrl: '${API_URL}', facebookId: '${FACEBOOK_ID}' };
EOF
          done
        '''
        sh 'npm ci'
        sh 'npx ng build --prod'
      }
    }
  }
}
```

- `withCredentials` reads the secrets you stored in Jenkins by their **ID** and exposes them as environment variables **only inside the block**. Jenkins also masks them as `****` in the console output.
- The Angular `environment` files are gitignored, so they do not exist in a fresh checkout. The pipeline writes them at build time. This is the standard way to inject per-environment config.
- Frontend deploy is simply `rsync` of `dist/frontend/` to `/var/www/neo/frontend`. nginx serves static files, so no restart is needed.

---

## Level 8: `post` blocks

```groovy
post {
  success { echo 'Deployment finished.' }
  failure { echo 'Deployment failed. Check the stage logs above.' }
  always  { cleanWs() }       // optional: wipe the workspace to save disk
}
```

`post` runs after all stages. Use it for notifications (email, Slack) and cleanup. `cleanWs()` needs the Workspace Cleanup plugin. On a small disk it is worth adding.

---

## Reading a failed build, the workflow you will use constantly
1. Open the build, click the red stage in **Stage View** or go to **Console Output**.
2. Scroll to the first error, not the last line. Later errors are usually consequences.
3. Reproduce it on the server as the user Jenkins runs as (`ubuntu`) and run the command manually in `/var/lib/jenkins/workspace/<job>_main`.
4. Fix it in the repo (not on the server), push, and let the pipeline run again.

Common failures here: `command not found` (PATH), `Permission denied` on `/var/www/neo` (ownership), `ECONNREFUSED` in the health check (missing `.env`), killed process during `ng build` (not enough RAM).

## Next topics to learn after this
1. Add a **Test** stage (`npm test`) before deploy, so failing tests block deployment.
2. **Parallel** stages: build backend and frontend at the same time.
3. **Rollback**: deploy into timestamped release folders and switch a `current` symlink.
4. **Notifications** through a Slack or email `post` block.
5. **Shared libraries** and **Docker agents** once you containerize.
