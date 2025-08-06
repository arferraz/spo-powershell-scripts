# SharePoint Online - Disable Access Requests for All Sites
# Updated for PnP PowerShell 3.0+ with Modern Authentication
# Requires PowerShell 7.4+ and PnP PowerShell 3.0+

<#
.SYNOPSIS
    Disables access requests across all SharePoint Online sites in a tenant using modern certificate-based authentication.
    
.DESCRIPTION
    This script connects to SharePoint Online using certificate-based authentication and disables access requests
    for all sites and subsites in the tenant. It uses modern PnP PowerShell authentication methods.
    
.PARAMETER TenantAdminURL
    The SharePoint Online tenant admin URL (e.g., https://yourtenant-admin.sharepoint.com)
    
.PARAMETER ClientId
    The Client ID (Application ID) from your Entra ID app registration
    
.PARAMETER TenantId
    The Tenant ID from your Entra ID (e.g., yourtenant.onmicrosoft.com)
    
.PARAMETER CertificatePath
    Path to the PFX certificate file for authentication
    
.PARAMETER CertificatePassword
    Password for the PFX certificate (optional)
    
.PARAMETER Thumbprint
    Certificate thumbprint if certificate is installed in certificate store (alternative to CertificatePath)
    
.EXAMPLE
    # Using certificate file
    .\Disable-AccessRequests-Modern.ps1 -TenantAdminURL "https://contoso-admin.sharepoint.com" -ClientId "your-client-id" -TenantId "contoso.onmicrosoft.com" -CertificatePath "C:\Certs\SPOApp.pfx" -CertificatePassword (ConvertTo-SecureString "password" -AsPlainText -Force)
    
.EXAMPLE
    # Using certificate thumbprint
    .\Disable-AccessRequests-Modern.ps1 -TenantAdminURL "https://contoso-admin.sharepoint.com" -ClientId "your-client-id" -TenantId "contoso.onmicrosoft.com" -Thumbprint "ABC123..."
    
.EXAMPLE
    # Interactive authentication (for testing)
    .\Disable-AccessRequests-Modern.ps1 -TenantAdminURL "https://contoso-admin.sharepoint.com" -ClientId "your-client-id" -Interactive
#>

param(
    [Parameter(Mandatory = $true)]
    [string]$TenantAdminURL,
    
    [Parameter(Mandatory = $true)]
    [string]$ClientId,
    
    [Parameter(ParameterSetName = "Certificate")]
    [string]$TenantId,
    
    [Parameter(ParameterSetName = "Certificate")]
    [string]$CertificatePath,
    
    [Parameter(ParameterSetName = "Certificate")]
    [SecureString]$CertificatePassword,
    
    [Parameter(ParameterSetName = "Thumbprint")]
    [string]$Thumbprint,
    
    [Parameter(ParameterSetName = "Interactive")]
    [switch]$Interactive
)

# Function to establish connection based on authentication method
function Connect-ToSharePointOnline {
    param(
        [string]$Url,
        [string]$ClientId,
        [string]$TenantId,
        [string]$CertificatePath,
        [SecureString]$CertificatePassword,
        [string]$Thumbprint,
        [bool]$Interactive
    )
    
    try {
        if ($Interactive) {
            Write-Host "Connecting to $Url using Interactive authentication..." -ForegroundColor Cyan
            Connect-PnPOnline -Url $Url -ClientId $ClientId -Interactive
        }
        elseif ($Thumbprint) {
            Write-Host "Connecting to $Url using Certificate Thumbprint..." -ForegroundColor Cyan
            Connect-PnPOnline -Url $Url -ClientId $ClientId -Tenant $TenantId -Thumbprint $Thumbprint
        }
        elseif ($CertificatePath) {
            Write-Host "Connecting to $Url using Certificate File..." -ForegroundColor Cyan
            if ($CertificatePassword) {
                Connect-PnPOnline -Url $Url -ClientId $ClientId -Tenant $TenantId -CertificatePath $CertificatePath -CertificatePassword $CertificatePassword
            } else {
                Connect-PnPOnline -Url $Url -ClientId $ClientId -Tenant $TenantId -CertificatePath $CertificatePath
            }
        }
        else {
            throw "No valid authentication method specified"
        }
        
        Write-Host "Successfully connected to $Url" -ForegroundColor Green
        return $true
    }
    catch {
        Write-Host "Failed to connect to $Url`: $($_.Exception.Message)" -ForegroundColor Red
        return $false
    }
}

# Function to disable access requests using modern PnP PowerShell
function Disable-PnPAccessRequest {
    param (
        [string]$WebUrl
    )

    try {
        Write-Host -ForegroundColor Yellow "Processing Access Request settings for: $WebUrl"
        
        # Connect to the specific web
        $connected = Connect-ToSharePointOnline -Url $WebUrl -ClientId $ClientId -TenantId $TenantId -CertificatePath $CertificatePath -CertificatePassword $CertificatePassword -Thumbprint $Thumbprint -Interactive $Interactive.IsPresent
        
        if (-not $connected) {
            Write-Host -ForegroundColor Red "`tFailed to connect to $WebUrl"
            return
        }

        # Get the web and check if it has unique permissions
        $web = Get-PnPWeb -Includes HasUniqueRoleAssignments
        
        if ($web.HasUniqueRoleAssignments) {
            # Use modern PnP PowerShell cmdlets
            try {
                # Method 1: Try using Set-PnPWeb (preferred method)
                Set-PnPWeb -RequestAccessEmail "" -UseAccessRequestDefault:$false
                Write-Host -ForegroundColor Green "`tAccess Request disabled using Set-PnPWeb on $WebUrl"
            }
            catch {
                # Method 2: Fallback to CSOM if Set-PnPWeb fails
                try {
                    $ctx = Get-PnPContext
                    $webObject = $ctx.Web
                    $ctx.Load($webObject)
                    $ctx.ExecuteQuery()
                    
                    $webObject.RequestAccessEmail = ""
                    $webObject.SetUseAccessRequestDefaultAndUpdate($false)
                    $webObject.Update()
                    $ctx.ExecuteQuery()
                    Write-Host -ForegroundColor Green "`tAccess Request disabled using CSOM on $WebUrl"
                }
                catch {
                    Write-Host -ForegroundColor Red "`tError disabling access request on $WebUrl`: $($_.Exception.Message)"
                }
            }
        } else {
            Write-Host -ForegroundColor Gray "`tWeb inherits permissions from parent: $WebUrl"
        }
    }
    catch {
        Write-Host -ForegroundColor Red "`tError processing $WebUrl`: $($_.Exception.Message)"
    }
    finally {
        # Disconnect to avoid connection limits
        try {
            Disconnect-PnPOnline -ErrorAction SilentlyContinue
        }
        catch {
            # Ignore disconnect errors
        }
    }
}

# Function to recursively process webs and subsites
function Process-WebRecursively {
    param (
        [string]$ParentWebUrl
    )

    # Process current web
    Disable-PnPAccessRequest -WebUrl $ParentWebUrl

    try {
        # Connect to get subsites
        $connected = Connect-ToSharePointOnline -Url $ParentWebUrl -ClientId $ClientId -TenantId $TenantId -CertificatePath $CertificatePath -CertificatePassword $CertificatePassword -Thumbprint $Thumbprint -Interactive $Interactive.IsPresent
        
        if ($connected) {
            # Get all subsites
            $subwebs = Get-PnPSubWeb -Recurse
            
            foreach ($subweb in $subwebs) {
                Write-Host "`tProcessing subweb: $($subweb.Url)" -ForegroundColor Yellow
                Disable-PnPAccessRequest -WebUrl $subweb.Url
            }
        }
    }
    catch {
        Write-Host "Error getting subsites for $ParentWebUrl`: $($_.Exception.Message)" -ForegroundColor Red
    }
    finally {
        try {
            Disconnect-PnPOnline -ErrorAction SilentlyContinue
        }
        catch {
            # Ignore disconnect errors
        }
    }
}

# Main script execution
Write-Host "SharePoint Online Access Request Disabler - Modern Authentication Version" -ForegroundColor Cyan
Write-Host "=========================================================================" -ForegroundColor Cyan

# Validate parameters
if (-not $Interactive -and -not $Thumbprint -and -not $CertificatePath) {
    Write-Host "Error: You must specify either -Interactive, -Thumbprint, or -CertificatePath parameter" -ForegroundColor Red
    return
}

if (($Thumbprint -or $CertificatePath) -and -not $TenantId) {
    Write-Host "Error: TenantId parameter is required when using certificate authentication" -ForegroundColor Red
    return
}

try {
    # Connect to tenant admin center
    Write-Host "`nConnecting to SharePoint Online Tenant Admin..." -ForegroundColor Cyan
    $connected = Connect-ToSharePointOnline -Url $TenantAdminURL -ClientId $ClientId -TenantId $TenantId -CertificatePath $CertificatePath -CertificatePassword $CertificatePassword -Thumbprint $Thumbprint -Interactive $Interactive.IsPresent
    
    if (-not $connected) {
        Write-Host "Failed to connect to tenant admin center. Exiting." -ForegroundColor Red
        return
    }

    # Get all sites in the tenant (excluding system sites)
    Write-Host "Retrieving all site collections..." -ForegroundColor Cyan
    $Sites = Get-PnPTenantSite | Where-Object {
        $_.Template -notin @(
            "SRCHCEN#0",           # Search Center
            "REDIRECTSITE#0",      # Redirect Site
            "SPSMSITEHOST#0",      # My Site Host
            "APPCATALOG#0",        # App Catalog
            "POINTPUBLISHINGHUB#0", # Publishing Hub
            "EDISC#0",             # eDiscovery
            "STS#-1",              # Private Site
            "TEAMCHANNEL#1"        # Teams Private Channel
        ) -and 
        $_.Url -notlike "*-my.sharepoint.com*" # Exclude OneDrive sites
    }

    Write-Host "Found $($Sites.Count) site collections to process" -ForegroundColor Green

    # Process each site collection
    $processedCount = 0
    foreach ($Site in $Sites) {
        $processedCount++
        Write-Host "`n[$processedCount/$($Sites.Count)] Processing Site Collection: $($Site.Url)" -ForegroundColor Cyan
        Write-Host "Site Title: $($Site.Title)" -ForegroundColor Gray
        
        try {
            Process-WebRecursively -ParentWebUrl $Site.Url
        }
        catch {
            Write-Host "Error processing site $($Site.Url): $($_.Exception.Message)" -ForegroundColor Red
        }
    }

    Write-Host "`nScript execution completed!" -ForegroundColor Green
    Write-Host "Processed $processedCount site collections" -ForegroundColor Green
}
catch {
    Write-Host "Error in main execution: $($_.Exception.Message)" -ForegroundColor Red
}
finally {
    # Clean up connection
    try {
        Disconnect-PnPOnline -ErrorAction SilentlyContinue
    }
    catch {
        # Ignore disconnect errors
    }
}

# Script setup instructions
Write-Host "`n" -NoNewline
Write-Host "SETUP INSTRUCTIONS:" -ForegroundColor Yellow
Write-Host "==================" -ForegroundColor Yellow
Write-Host "1. Install PowerShell 7.4+ from https://github.com/PowerShell/PowerShell/releases"
Write-Host "2. Install PnP PowerShell 3.0+: Install-Module -Name PnP.PowerShell -Force -AllowClobber"
Write-Host "3. Create an Entra ID App Registration with SharePoint permissions"
Write-Host "4. Generate a certificate or use interactive authentication"
Write-Host "5. Run this script with appropriate parameters"
Write-Host ""
Write-Host "For help with app registration: https://pnp.github.io/powershell/articles/registerapplication.html" -ForegroundColor Cyan