function Start-PasswordExpirationNotices {
    param (
        [System.Collections.IDictionary] $EmailParameters,
        [System.Collections.IDictionary] $ConfigurationParameters
    )
    
    write-host "get Users"
    # Gather the users with password expriations coming soon
    $Users = Get-UsersExipringPasswords $ConfigurationParameters

    write-host "Send User Emails"
    # Send notification emails to users with expiring passwords
    Send-UserExpirationEmail $Users $EmailParameters $ConfigurationParameters

    write-host "sendadminemails"
    # Send summary email to administrative users
    Send-AdminExpirationEmail $Users $EmailParameters $ConfigurationParameters
}