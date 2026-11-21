properties([
  disableConcurrentBuilds(),
  parameters([choice(name: 'TARGET', choices: ['local', 'aws'], description: 'Build locally or deploy to the existing EKS lab')])
])

node {
  stage('Checkout') {
    checkout scm
    env.REVISION = sh(script: 'git rev-parse HEAD', returnStdout: true).trim()
  }
  stage('Test') {
    sh '''
      set -eu
      for service in user-service order-service web-app; do
        npm ci --prefix "services/$service"
        npm test --prefix "services/$service"
      done
    '''
  }
  env.DEMO_TARGET = params.TARGET ?: "local"
  stage('Build and scan') {
    sh 'bash ops/aws-demo/images.sh "$DEMO_TARGET" "$REVISION"'
  }
  if (env.DEMO_TARGET == 'aws') {
    stage('Deploy and smoke test') {
      sh 'bash ops/aws-demo/deploy-apps.sh "$REVISION"'
    }
  }
}
