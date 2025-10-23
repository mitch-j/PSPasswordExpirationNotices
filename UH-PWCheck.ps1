# Import-Module .\PSPasswordExpirationNotifications.psd1 -Force

. .\Public\Get-UserExpiringPasswords.ps1
. .\Public\Send-AdminExpirationEmail.ps1
. .\Public\Send-UserExpirationEmail.ps1
. .\Public\Start-PasswordExpirationNotices.ps1

$PSDefaultParameterValues['Out-File:Encoding']   = 'utf8'
$PSDefaultParameterValues['Set-Content:Encoding'] = 'utf8'
$PSDefaultParameterValues['Add-Content:Encoding'] = 'utf8'

$EmailParameters = @{
    EmailFrom            = "helpdesk@unitedhardware.com"
    EmailTo              = "helpdesk@unitedhardware.com" # your default email field
    EmailCC              = ""
    EmailBCC             = ""
    EmailReplyTo         = "helpdesk@unitedhardware.com" # email to use when users press Reply
    EmailServer          = "relay.unitedhardware.com"
    EmailServerPassword  = ""
    EmailServerPort      = "587"
    EmailServerLogin     = ""
    EmailServerEnableSSL = 1
    EmailEncoding        = "UTF-8"
}

$ConfigurationParameters = @{
    CompanyName         = "United Hardware"   # Company Name for Email Templates
    webmail             = "https://hybrid.unitedhardware.com/owa" # URL for webmail to change password
    helpdeskemail       = "helpdesk@unitedhardware.com" # Email Address for the helpdesk
    useremailtemplate   = ".\Private\UserExpirationEmailTemplate.html" # Source HTML file for email to send to users
    adminemailtemplate  = ".\Private\AdminExpirationEmailTemplate.html" # Source HTML file for email to send to admins
    manageremailtemplate = ".\Private\ManagerExpirationEmailTemplate.html" # Source HTML file for email to sendd to managers
    NotificationDays    = 14,7,6,5,4,3,2,1,0  # Send notices to users who's passwords expire in this many days.
    useremailsubject    = "ACTION REQUIRED: Your Password Expires in <<UserMessage>>"
    adminemailsubject   = "<<CompanyName>> Password Expiration Summary"
    adminemailto        = "PasswordNotifications@UnitedHardware.com"
}

Start-PasswordExpirationNotices $EmailParameters $ConfigurationParameters