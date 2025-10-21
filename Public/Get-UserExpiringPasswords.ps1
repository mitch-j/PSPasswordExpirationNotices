
function Get-UsersExipringPasswords {
<#
.SYNOPSIS
    Returns a list of users with passwords that are expiring soon.
.DESCRIPTION
    Searches the AD domain for accounts with passwords that are expiring soon.
.EXAMPLE
    PS C:\> Get-UserExpiringPasswords
    
.INPUTS
    Passed a parameter that includes the configuration details we are to use.
.OUTPUTS
    Outputs an object filled with user information about upcoming password expirations.
.NOTES
#>
    [cmdletbinding()]
    param (
        # Threshold of password expiration to check. If no value is passed, default to 14 days.
        [Parameter(Position=1)]
        [System.Collections.IDictionary] $ConfigurationParameters
    )

    # Time / Date Info used for calculating when passwords will expire
    $start = [datetime]::Now
    $today = $start
    $midnight = $start.Date.AddDays(1)
    $timeToMidnight = New-TimeSpan -Start $start -end $midnight.Date
    $midnight2 = $start.Date.AddDays(2)
    $timeToMidnight2 = New-TimeSpan -Start $start -end $midnight2.Date

    # Declare some Variables for use Later
    $Results = @()

    # Load AD Module so we can gather the info we need.
    try{
        Import-Module ActiveDirectory -ErrorAction Stop
    }
    catch{
        Write-Warning "Unable to load Active Directory PowerShell Module, exiting."
        exit
    }

    # We find the highest number of days out we will notify users. Default to notifying 14 days before password expiration
    $ExpireInDays = 14
    If ($ConfigurationParameters.NotificationDays.count -gt 0) {
        # We were passed an array of days to notify users on with at least one day defined.
        $ExpireInDays = ($ConfigurationParameters.NotificationDays | Measure-Object -Maximum).Maximum
    }
  
    # Gather users who are enabled, have password expiration enabled, and their passwords haven't expired.
    Write-Verbose "Searching AD for accounts that are enabled, have password expiration enabled, and their passwords haven't expired."

    try {
        $users = get-aduser -filter {(Enabled -eq $true) -and (PasswordNeverExpires -eq $false)} -properties Name, PasswordNeverExpires, PasswordExpired, PasswordLastSet, EmailAddress, Office, Manager | Where-Object { $_.passwordexpired -eq $false }
    }
    catch {
        Write-Verbose "Unable to get list of users from AD, exiting."
        exit
    }
    # Count Users
    $usersCount = $users.Count
    Write-Verbose "Found $usersCount User Objects"

    # Find Default Password Age for the domain
    try {
        $defaultMaxPasswordAge = (Get-ADDefaultDomainPasswordPolicy -ErrorAction Stop).MaxPasswordAge.Days 
        Write-Verbose "Domain Default Password Age: $defaultMaxPasswordAge"
    }
    Catch {
        Write-Verbose "Unable to Get Domain Default Password Age. Using 180."
        $defaultMaxPasswordAge = 180
    }

    # Process Each User for Password Expiry
    Write-Verbose "Process User Objects"
    foreach ($user in $users) {
        # Store User information
        write-verbose "Gathering info on $User.Name"
        $samAccountName = $user.SamAccountName
        If ($null -ne $user.Manager ) {
            $UserManager = Get-Aduser ($user.Manager) -properties emailAddress | select-object Name,EmailAddress
        } else {
            $userManager = New-Object System.Object

            $userManager | Add-Member -Type NoteProperty -Name Name -Value "N/A"
            $userManager | Add-Member -Type NoteProperty -Name EmailAddress -Value "N/A"
        }

        # Check for Fine Grained Password
        $maxPasswordAge = $defaultMaxPasswordAge

        try {
            $PasswordPol = (Get-AduserResultantPasswordPolicy $user) 
            if ($null -ne $PasswordPol) {
                $maxPasswordAge = ($PasswordPol).MaxPasswordAge.Days
            }
        }
        Catch {
            Write-Verbose "Unable to get User Password Policy, using Domain Default $maxPasswordAge"
        }

        # Determine Number of days till password expires
        $expireson = $User.PasswordLastSet.AddDays($maxPasswordAge)
        $daysToExpire = New-TimeSpan -Start $today -End $ExpiresOn

        # If the password is expiring within the threshold, gather some information about the user to return.
        if ($daysToExpire.Days -lt $ExpireInDays) {
            # Create User Object
            $userObj = New-Object System.Object

            $userObj | Add-Member -Type NoteProperty -Name UserMessage -Value "."
            # Round Expiry Date Up or Down and generate a user message.
            if(($daysToExpire.Days -eq "0") -and ($daysToExpire.TotalHours -le $timeToMidnight.TotalHours)) {
                $userObj.UserMessage = "today!"
            }
            if(($daysToExpire.Days -eq "0") -and ($daysToExpire.TotalHours -gt $timeToMidnight.TotalHours) -or ($daysToExpire.Days -eq "1") -and ($daysToExpire.TotalHours -le $timeToMidnight2.TotalHours)) {
                $userObj.UserMessage = "tomorrow!"
            }
            if(($daysToExpire.Days -ge "1") -and ($daysToExpire.TotalHours -gt $timeToMidnight2.TotalHours)) {
                $days = $daysToExpire.TotalDays
                $days = [math]::Round($days)
                $userObj.UserMessage = "in $days days."
            }

            Write-verbose "$User.name's password expires $($UserObj.UserMessage.tostring())"
            $daysToExpire = [math]::Round($daysToExpire.TotalDays)
            $userObj | Add-Member -Type NoteProperty -Name UserName -Value $samAccountName
            $userObj | Add-Member -Type NoteProperty -Name Name -Value $user.Name
            $userObj | Add-Member -Type NoteProperty -Name FirstName -Value $user.GivenName
            $userObj | Add-Member -Type NoteProperty -Name EmailAddress -Value $user.emailaddress
            $userObj | Add-Member -Type NoteProperty -Name PasswordSet -Value $user.PasswordLastSet
            $userObj | Add-Member -Type NoteProperty -Name DaysToExpire -Value $daysToExpire
            $userObj | Add-Member -Type NoteProperty -Name ExpiresOn -Value $expiresOn
            $userObj | Add-Member -Type NoteProperty -Name MaxPasswordAge -Value $maxPasswordAge
            $userObj | Add-Member -Type NoteProperty -Name Manager -Value $UserManager.Name
            $userObj | Add-Member -Type NoteProperty -Name ManagerEmail -Value $UserManager.Email
            $userObj | Add-Member -Type NoteProperty -Name Office -Value $user.Office
            # Add this user's info to the results we've gathered.
            $results += $userObj
        }
    }
    return $results
}