# SharePoint Online - App Registration Setup Script
# This script helps create an Entra ID App Registration for PnP PowerShell authentication

<#
.SYNOPSIS
    Creates an Entra ID App Registration with certificate authentication for PnP PowerShell
    
.DESCRIPTION
    This script automates the creation of an Entra ID App Registration and generates
    the necessary certificate for secure, unattended SharePoint Online authentication.
    
.PARAMETER ApplicationName
    Name for the Entra ID Application Registration
    
.PARAMETER TenantName
    Your tenant name (e.g., contoso for contoso.onmicrosoft.com)
    
.PARAMETER CertificatePassword
    Password to protect the certificate private key
    
.PARAMETER OutputPath
    Path where certificate files will be saved (default: current directory)
    
.EXAMPLE
    .\Setup-SPOAppRegistration.ps1 -ApplicationName "SPO-AccessRequest-Manager" -TenantName "contoso" -CertificatePassword "YourSecurePassword123!" -OutputPath "C:\Certificates"
#>

param(
    [Parameter(Mandatory = $true)]
    [string]$ApplicationName = "SPO-AccessRequest-Manager",
    
    [Parameter(Mandatory = $true)]
    [string]$TenantName,
    
    [Parameter(Mandatory = $true)]
    [string]$CertificatePassword,
    
    [Parameter()]
    [string]$OutputPath = "."
)

Write-Host "SharePoint Online App Registration Setup" -ForegroundColor Cyan
Write-Host "=========================================" -ForegroundColor Cyan

try {
    # Check if PnP PowerShell is installed
    $pnpModule = Get-Module -ListAvailable -Name PnP.PowerShell
    if (-not $pnpModule) {
        Write-Host "PnP PowerShell module not found. Installing..." -ForegroundColor Yellow
        Install-Module -Name PnP.PowerShell -Force -AllowClobber -Scope CurrentUser
        Write-Host "PnP PowerShell module installed successfully" -ForegroundColor Green
    } else {
        Write-Host "PnP PowerShell module found: Version $($pnpModule.Version)" -ForegroundColor Green
    }

    # Import the module
    Import-Module -Name PnP.PowerShell -Force

    # Create secure password
    $securePassword = ConvertTo-SecureString -String $CertificatePassword -AsPlainText -Force

    # Create the app registration with certificate
    Write-Host "`nCreating Entra ID App Registration with certificate..." -ForegroundColor Cyan
    
    $appResult = Register-PnPEntraIDApp -ApplicationName $ApplicationName `
                                       -Tenant "$TenantName.onmicrosoft.com" `
                                       -OutPath $OutputPath `
                                       -CertificatePassword $securePassword `
                                       -DeviceLogin

    # Display results
    Write-Host "`nApp Registration Created Successfully!" -ForegroundColor Green
    Write-Host "=====================================" -ForegroundColor Green
    Write-Host "Application Name: $ApplicationName" -ForegroundColor White
    Write-Host "Client ID: $($appResult.'AzureAppId/ClientId')" -ForegroundColor White
    Write-Host "Tenant ID: $TenantName.onmicrosoft.com" -ForegroundColor White
    Write-Host "Certificate Files Location: $OutputPath" -ForegroundColor White
    Write-Host "Certificate Password: [PROTECTED]" -ForegroundColor White

    # Show the files created
    Write-Host "`nCertificate Files Created:" -ForegroundColor Yellow
    Write-Host "- $ApplicationName.cer (Public certificate - uploaded to app registration)" -ForegroundColor Gray
    Write-Host "- $ApplicationName.pfx (Private certificate - keep secure!)" -ForegroundColor Gray

    # Create a configuration file with the details
    $configPath = Join-Path $OutputPath "SPO-Config.json"
    $config = @{
        ApplicationName = $ApplicationName
        ClientId = $appResult.'AzureAppId/ClientId'
        TenantId = "$TenantName.onmicrosoft.com"
        CertificatePath = Join-Path $OutputPath "$ApplicationName.pfx"
        CertThumbprint = $appResult.ThumbPrint
        CreatedDate = Get-Date -Format "yyyy-MM-dd HH:mm:ss"
    } | ConvertTo-Json -Depth 3

    $config | Out-File -FilePath $configPath -Encoding UTF8
    Write-Host "`nConfiguration saved to: $configPath" -ForegroundColor Green

    # Display usage examples
    Write-Host "`n" -NoNewline
    Write-Host "USAGE EXAMPLES:" -ForegroundColor Yellow
    Write-Host "===============" -ForegroundColor Yellow
    Write-Host "1. Using Certificate File:" -ForegroundColor White
    Write-Host "   Connect-PnPOnline -Url `"https://$TenantName-admin.sharepoint.com`" -ClientId `"$($appResult.'AzureAppId/ClientId')`" -Tenant `"$TenantName.onmicrosoft.com`" -CertificatePath `"$OutputPath\$ApplicationName.pfx`" -CertificatePassword (ConvertTo-SecureString `"$CertificatePassword`" -AsPlainText -Force)" -ForegroundColor Gray

    Write-Host "`n2. Using Certificate Thumbprint (if certificate is in certificate store):" -ForegroundColor White
    Write-Host "   Connect-PnPOnline -Url `"https://$TenantName-admin.sharepoint.com`" -ClientId `"$($appResult.'AzureAppId/ClientId')`" -Tenant `"$TenantName.onmicrosoft.com`" -Thumbprint `"$($appResult.ThumbPrint)`"" -ForegroundColor Gray

    Write-Host "`n3. Script Parameters:" -ForegroundColor White
    Write-Host "   .\updated-disable-access-requests.ps1 -TenantAdminURL `"https://$TenantName-admin.sharepoint.com`" -ClientId `"$($appResult.'AzureAppId/ClientId')`" -TenantId `"$TenantName.onmicrosoft.com`" -CertificatePath `"$OutputPath\$ApplicationName.pfx`" -CertificatePassword (ConvertTo-SecureString `"$CertificatePassword`" -AsPlainText -Force)" -ForegroundColor Gray

    Write-Host "`n" -NoNewline
    Write-Host "IMPORTANT SECURITY NOTES:" -ForegroundColor Red
    Write-Host "=========================" -ForegroundColor Red
    Write-Host "- Store the .pfx file and password securely" -ForegroundColor Yellow
    Write-Host "- The .pfx file contains the private key and should never be shared" -ForegroundColor Yellow
    Write-Host "- Consider using Azure Key Vault or similar for production environments" -ForegroundColor Yellow
    Write-Host "- Regularly rotate certificates (recommended: annually)" -ForegroundColor Yellow

    Write-Host "`n" -NoNewline
    Write-Host "NEXT STEPS:" -ForegroundColor Green
    Write-Host "===========" -ForegroundColor Green
    Write-Host "1. Test the connection using one of the examples above" -ForegroundColor White
    Write-Host "2. Run the updated-disable-access-requests.ps1 script" -ForegroundColor White
    Write-Host "3. Monitor the app registration for any permission changes needed" -ForegroundColor White

}
catch {
    Write-Host "Error creating app registration: $($_.Exception.Message)" -ForegroundColor Red
    Write-Host "`nTroubleshooting:" -ForegroundColor Yellow
    Write-Host "- Ensure you have permissions to create app registrations in Entra ID" -ForegroundColor Gray
    Write-Host "- Check if you have the latest version of PnP PowerShell installed" -ForegroundColor Gray
    Write-Host "- Verify your tenant name is correct" -ForegroundColor Gray
}

Write-Host "`nSetup script completed." -ForegroundColor Cyan