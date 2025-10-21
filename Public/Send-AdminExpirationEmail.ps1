    <#
    .SYNOPSIS
        Sends a summary email of all users that have passwords expiring within a set timeframe.
    .DESCRIPTION
        Sends a summary email of all users that have passwords expiring within a set timeframe.
    .EXAMPLE
        PS C:\> Send-AdminExpirationEmail $Users $EmailParameters $ConfigurationParameters
        
    .INPUTS
        $ExpiringUsers = results of a get-aduser query. Can be gathered from get-userexpiringpasswords
        $EmailParameters = Defined in teh script that calls teh functionin the module. Includes email server details.
        $ConfigurationParameters = Defined in the script that calls the functions in the module includes the configuration details we are to use.


    .OUTPUTS
        Outputs an email to admin users.
    .NOTES
    #>


function Send-AdminExpirationEmail {

    [CmdletBinding()]
    param(
        $ExpiringPWUsers,
        [System.Collections.IDictionary] $EmailParameters,
        [System.Collections.IDictionary] $ConfigurationParameters
    )

    # Import the HTML template that will be used for the summary email sent to admins.
    [string]$AdminEmail = Get-Content $ConfigurationParameters.AdminEmailTemplate

    $AdminEmailSubject = $ConfigurationParameters.AdminEmailSubject
    $adminEmailTo = $ConfigurationParameters.adminEmailTo

    write-host "Sending Admin Email to $adminemailto"

    # We find the highest number of days out we will notify users. Default to notifying 14 days before password expiration
    $ExpireInDays = 14
    If ($ConfigurationParameters.NotificationDays.count -gt 0) {
        # We were passed an array of days to notify users on with at least one day defined.
        $ExpireInDays = ($ConfigurationParameters.NotificationDays | Measure-Object -Maximum).Maximum
    }

    # Get users who's passwords have already expired.
    $ExpiredPWUsers = get-aduser -filter {(Enabled -eq $true) -and (PasswordNeverExpires -eq $false)} -properties PasswordNeverExpires, PasswordExpired, PasswordLastSet, EmailAddress, Manager, Office 
    $ExpiredPWUsers = $ExpiredPWUsers | Where-Object { $_.passwordexpired -eq $true }
    $ExpiredPWUsers = $ExpiredPWUsers | Select-Object Name, PasswordExpired, EmailAddress, Office, PasswordLastSet, @{Name='Manager';Expression={ (($_ |Get-ADUser -Properties manager).manager | Get-ADUser).Name}}
    $ExpiredPWUsers = $ExpiredPWUsers | Sort-object -property PasswordLastSet
    
    # Get users who are locked out
    $LockedUsers = Search-ADAccount -LockedOut
    $LockedUsers = $LockedUsers | Get-ADUser -Properties lockoutTime,Manager,Office 
    $LockedUsers = $LockedUsers | Select-object Name, @{Name='Manager';Expression={ (($_ |Get-ADUser -Properties manager).manager | Get-ADUser).Name}} , @{Name="LockoutTime";Expression={([datetime]::FromFileTime($_.lockoutTime).ToLocalTime())}} 
    $LockedUsers = $LockedUsers | Sort-object LockoutTime -Descending

    # Get Accounts that are Expiring
    $ExpiringAccounts = search-adaccount -AccountExpiring -TimeSpan 7.00:00:00
    $ExpiringAccounts = $ExpiringAccounts | Where-Object { $_.Enabled -eq $true}
    $ExpiringAccounts = $ExpiringAccounts | Select-Object Name, DistinguishedName, AccountExpirationDate, LastLogonDate
    $ExpiringAccounts = $ExpiringAccounts | Sort-Object AccountExpirationDate

    # Get Accounts that are Expiring
    $ExpiredAccounts = search-adaccount -AccountExpired
    $ExpiredAccounts = $ExpiredAccounts | Where-Object { $_.Enabled -eq $true}
    $ExpiredAccounts = $ExpiredAccounts | Select-Object Name, DistinguishedName, AccountExpirationDate, LastLogonDate
    $ExpiredAccounts = $ExpiredAccounts | Sort-Object AccountExpirationDate

    # Count the users in the report
    $ExpiringPWCount = $ExpiringPWUsers.Count
    $ExpiredPWCount = $ExpiredPWUsers.count
    $LockedCount = ($LockedUsers | Measure-Object).count
    $ExpiringCount = ($ExpiringAccounts | Measure-Object).count
    $ExpiredCount = ($ExpiredAccounts | Measure-object).count

    write-host "Reporting on: $ExpiringPWCount Expiring password Users, $ExpiredPWCount Expired password Users, $LockedCount Locked Out Users, $ExpiringCount Expiring Users, and $ExpiredCount Expired Users"
    $AdminSummary = "<p>$ExpiringPWCount users have passwords that will expire in the next $ExpireInDays days.<br />"
    $AdminSummary += "There are $ExpiredPWCount users with expired passwords.<br />"
    $AdminSummary += "There are $LockedCount users that are locked out.<br />"
    $AdminSummary += "There are $ExpiringCount accounts expiring soon.<br />"
    $AdminSummary += "There are $ExpiredCount expired accounts.</p>"

    # Summarize users with upcoming password expirations.
    if ($ExpiringPWCount -le 0) {
        $AdminSummary += "<p class='title'>No Users With Expiring Passwords</p>"
    } else {
        $AdminSummary += "<p class='title'>Expiring Users:</p>

        <table border=1>
            <tr>
              <th width=20% align='center'>Name</th>
              <th width=20% align='center'>Manager</th>
              <th width=20% align='center'>PW Last Set</th>
              <th width=20% align='center'>PW Expires On</th>
              <th width=20% align='center'>Days To Expire</th>
            </tr>
            "
        $ExpiringPWUsers = $ExpiringPWUsers | Sort-object -property DaysToExpire
        # Cycle through all the users with expiring passwords and build a summary with their Info.
        foreach ($user in $ExpiringPWUsers) {
            # Set the CSS Style of message for this user. normal|warning|redalert
            if ($user.DaysToExpire -lt 2 ) {
                # The password is expiring in less than 2 days. Red Alert
                $messageStyle = "redalert" 
            } elseif ($user.DaysToExpire -lt 6 ) {
                # The password expires in less than a week, yellow warning
                $messageStyle = "warning"
            } else {
                # The password expires in more than a week. Normal text style
                $messageStyle = "normal"
            }

            $AdminSummary += "<tr>
            <td> $($user.Name) </td>
            <td align='center'> $($user.Manager) </td>
            <td align='center'> $($user.PasswordSet.tostring('MM/dd/yyyy')) </td>
            <td class='$messageStyle' align='center'> $($user.ExpiresOn.tostring('MM/dd/yyyy')) </td>
            <td class='$messageStyle' align='center'> $($user.DaysToExpire) </td>
            </tr>
            "               
        }
        $AdminSummary += "</table>"
    }

    # Summarize users with expired passwords.
    if ($ExpiredPWCount -le 0) {
        $AdminSummary += "<p class='title'>No users with Expired Passwords.</p>"
    } else {
        $AdminSummary += "<p class='title'>Accounts with Expired Passwords:</p>

        <table width=100% border=1>
            <tr>
              <th width=40% align='center'>Name</th>
              <th width=20% align='center'>Manager</th>
              <th width=20% align='center'>PW Last Set</th>
            </tr>
            "
        # Cycle through all the users with expiring passwords and build a summary with their Info.
        foreach ($ExpiredPWUser in $ExpiredPWUsers) {
            if ($Null -ne $ExpiredPWUser.PasswordLastSet){
                $PasswordLastSet =  $($ExpiredPWuser.PasswordLastSet.tostring('MM/dd/yyyy'))
            } Else {
                $PasswordLastSet = "Never"
            }
            # Set the CSS Style of message for this user. normal|warning|redalert
            $messageStyle = "redalert" 

            $AdminSummary += "<tr>
            <td align='center'> $($ExpiredPWUser.Name) </td>
            <td> $($ExpiredPWUser.Manager) </td>
            <td class='$messageStyle' align='center'> $PasswordLastSet </td>
            </tr>
            "               
        }
        $AdminSummary += "</table>"
    }

    # Summarize users with Locked Accounts.
    if ($LockedCount -le 0) {
        $AdminSummary += "<p class='title'>No users with Locked Accounts.</p>"
    } else {
        $AdminSummary += "<p class='title'>Locked Out Users:</p>

        <table width=100% border=1>
            <tr>
              <th width=40% align='center'>Name</th>
              <th width=20% align='center'>Manager</th>
              <th width=20% align='center'>Lockout Time</th>
            </tr>
            "

        # Cycle through all the users with expiring passwords and build a summary with their Info.
        foreach ($LockedUser in $LockedUsers) {
            # Set the CSS Style of message for this user. normal|warning|redalert
            $messageStyle = "redalert" 

            $AdminSummary += "<tr>
            <td align='center'> $($LockedUser.Name) </td>
            <td> $($LockedUser.Manager) </td>
            <td> $($LockedUser.LockoutTime) </td>
            </tr>
            "               
        }
        $AdminSummary += "</table>"
    }

    # Summarize accounts expiring soon.
    if ($ExpiringCount -le 0) {
        $AdminSummary += "<p class='title'>No Expiring Accounts</p>"
    } else {
        $AdminSummary += "<p class='title'>Expiring Accounts:</p>

        <table border=1>
            <tr>
              <th width=20% align='center'>Name</th>
              <th width=50% align='center'>Description</th>
              <th width=15% align='center'>Last Logon</th>
              <th width=15% align='center'>Account Expiration Date</th>
            </tr>
            "

        foreach ($ExpiringAccount in $ExpiringAccounts) {
            $UserDescription = (get-aduser -identity $ExpiringAccount.DistinguishedName -property Description).Description

            $AdminSummary += "<tr>
            <td> $($ExpiringAccount.Name) </td>
            <td align='center'> $UserDescription </td>
            <td align='center'> $($ExpiringAccount.LastLogonDate.tostring('MM/dd/yyyy')) </td>
            <td align='center'> $($ExpiringAccount.AccountExpirationDate.tostring('MM/dd/yyyy')) </td>
            </tr>
            "               
        }
        $AdminSummary += "</table>"
    }
    # Summarize accounts that have expired.
    if ($ExpiredCount -le 0) {
        $AdminSummary += "<p class='title'>No Expired Accounts</p>"
    } else {
        $AdminSummary += "<p class='title'>Expired Accounts:</p>

        <table border=1>
            <tr>
              <th width=20% align='center'>Name</th>
              <th width=50% align='center'>Description</th>
              <th width=15% align='center'>Last Logon</th>
              <th width=15% align='center'>Account Expiration Date</th>
            </tr>
            "

        foreach ($ExpiredAccount in $ExpiredAccounts) {
            $UserDescription = (get-aduser -identity $ExpiredAccount.DistinguishedName -property Description).Description

            $AdminSummary += "<tr>
            <td> $($ExpiredAccount.Name) </td>
            <td align='center'> $UserDescription </td>
            <td align='center'> $($ExpiredAccount.LastLogonDate.tostring('MM/dd/yyyy')) </td>
            <td align='center'> $($ExpiredAccount.AccountExpirationDate.tostring('MM/dd/yyyy')) </td>
            </tr>
            "               
        }
        $AdminSummary += "</table>"
    }

    # Fill in data that's the same for all summary emails
    $AdminEmail = $AdminEmail -replace "<<CompanyName>>", $ConfigurationParameters.CompanyName
    $AdminEmail = $AdminEmail -replace "<<AdminSummary>>",$AdminSummary
    $AdminEmailSubject = $AdminEmailSubject -replace "<<CompanyName>>", $ConfigurationParameters.CompanyName

    $AdminEmail = $AdminEmail.ToString()
    # Send the email
    Send-Mailmessage -smtpServer $EmailParameters.EmailServer -from $EmailParameters.EmailFrom -to $adminemailto -subject $AdminEmailSubject -body $AdminEmail -bodyasHTML -Encoding $EmailParameters.EmailEncoding -ErrorAction Stop
}
