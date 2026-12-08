import com.cloudbees.plugins.credentials.CredentialsScope
import com.cloudbees.plugins.credentials.SystemCredentialsProvider
import com.cloudbees.plugins.credentials.domains.Domain
import hudson.plugins.git.BranchSpec
import hudson.plugins.git.GitSCM
import hudson.plugins.git.UserRemoteConfig
import hudson.plugins.git.extensions.impl.CloneOption
import hudson.security.FullControlOnceLoggedInAuthorizationStrategy
import hudson.security.HudsonPrivateSecurityRealm
import hudson.util.Secret
import jenkins.model.Jenkins
import jenkins.security.ApiTokenProperty
import org.jenkinsci.plugins.plaincredentials.impl.StringCredentialsImpl
import org.jenkinsci.plugins.workflow.cps.CpsScmFlowDefinition
import org.jenkinsci.plugins.workflow.job.WorkflowJob

def jenkins = Jenkins.get()
def realm = new HudsonPrivateSecurityRealm(false)
def user = realm.createAccount('verify', System.getenv('JENKINS_VERIFY_PASSWORD'))
jenkins.setSecurityRealm(realm)
def authorization = new FullControlOnceLoggedInAuthorizationStrategy()
authorization.setAllowAnonymousRead(false)
jenkins.setAuthorizationStrategy(authorization)
jenkins.setNumExecutors(1)
jenkins.save()

def credential = new StringCredentialsImpl(
    CredentialsScope.GLOBAL, 'sonarqube-token', 'Ephemeral analysis token',
    Secret.fromString(System.getenv('JENKINS_VERIFY_SONAR_TOKEN'))
)
SystemCredentialsProvider.getInstance().getStore().addCredentials(Domain.global(), credential)

def ref = System.getenv('JENKINS_VERIFY_GIT_REF')
def remote = new UserRemoteConfig(
    System.getenv('JENKINS_VERIFY_GIT_URL'), 'origin',
    "+${ref}:refs/remotes/origin/lab-verification".toString(), null
)
def clone = new CloneOption(false, false, null, 10)
clone.setHonorRefspec(true)
def git = new GitSCM(
    [remote], [new BranchSpec(System.getenv('JENKINS_VERIFY_GIT_SHA'))],
    false, [], null, null, [clone]
)
def job = jenkins.createProject(WorkflowJob, 'nt548-verification')
job.setDefinition(new CpsScmFlowDefinition(git, 'Jenkinsfile'))
job.save()

def token = user.getProperty(ApiTokenProperty.class).generateNewToken('Lab verification').plainValue
def tokenFile = new File(jenkins.getRootDir(), 'verification-api-token')
tokenFile.createNewFile()
tokenFile.setReadable(false, false)
tokenFile.setReadable(true, true)
tokenFile.text = token
