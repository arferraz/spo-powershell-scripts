# SharePoint Online Access Request Management Scripts

A comprehensive solution for managing SharePoint Online access requests through automated PowerShell scripts. This repository contains two essential scripts for setting up Entra ID app registration and disabling access requests across all SharePoint Online sites.

## 📁 Repository Contents

- **`setup-spo-app-registration.ps1`** - Automates the creation and configuration of Entra ID app registration with necessary certificates
- **`updated-disable-access-requests.ps1`** - Disables access requests across all SharePoint Online sites using app-only authentication
- **`README.md`** - This comprehensive documentation

## 🚀 Quick Start

### Prerequisites

- **PowerShell 5.1** or higher
- **Administrator privileges** on your local machine
- **Global Administrator** or **Application Administrator** rights in Azure AD/Entra ID
- **SharePoint Administrator** permissions
- **Microsoft Graph PowerShell SDK** module
- **PnP PowerShell** module

### Required PowerShell Modules

```powershell
# Install required modules
Install-Module Microsoft.Graph -Force -AllowClobber
Install-Module PnP.PowerShell -Force -AllowClobber
```

## 📋 Step-by-Step Setup Guide

### Step 1: Run the App Registration Setup Script

```powershell
.\setup-spo-app-registration.ps1 -AppName "SPO-AccessRequest-Manager" -TenantId "your-tenant-id"
```

#### Parameters for `setup-spo-app-registration.ps1`:

| Parameter | Type | Required | Description |
|-----------|------|----------|-------------|
| `AppName` | String | Yes | Name for the Entra ID application registration |
| `TenantId` | String | Yes | Your Azure tenant ID (GUID format) |
| `CertificatePassword` | SecureString | No | Password for the certificate (will prompt if not provided) |
| `CertificateValidityYears` | Integer | No | Certificate validity period (default: 2 years) |
| `OutputPath` | String | No | Path to save certificate and configuration files (default: current directory) |

#### What this script does:

1. **Creates Entra ID App Registration** with appropriate permissions
2. **Generates self-signed certificate** for authentication
3. **Configures API permissions** for SharePoint and Microsoft Graph
4. **Exports certificate** files (.cer and .pfx)
5. **Saves configuration** details for the next script

### Step 2: Grant Admin Consent

After running the setup script:

1. Navigate to **Azure Portal > Entra ID > App registrations**
2. Find your newly created application
3. Go to **API permissions**
4. Click **"Grant admin consent for [Your Organization]"**
5. Confirm the consent

### Step 3: Run the Access Request Disable Script

```powershell
.\updated-disable-access-requests.ps1 -TenantUrl "https://yourtenant.sharepoint.com" -AppId "your-app-id" -CertificatePath "path\to\certificate.pfx" -CertificatePassword $securePassword
```

#### Parameters for `updated-disable-access-requests.ps1`:

| Parameter | Type | Required | Description |
|-----------|------|----------|-------------|
| `TenantUrl` | String | Yes | SharePoint Online tenant URL |
| `AppId` | String | Yes | Application (Client) ID from step 1 |
| `CertificatePath` | String | Yes | Path to the .pfx certificate file |
| `CertificatePassword` | SecureString | Yes | Password for the certificate |
| `LogPath` | String | No | Path for log files (default: .\logs) |
| `Whatif` | Switch | No | Preview changes without applying them |

## 🔧 Detailed Parameter Explanations

### Certificate Management

- **Certificate Type**: Self-signed X.509 certificate
- **Key Length**: 2048-bit RSA
- **Validity**: Configurable (default 2 years)
- **Storage**: Both .cer (public) and .pfx (private) formats

### API Permissions Required

The app registration requires these Microsoft Graph permissions:

- **Sites.FullControl.All** (Application)
- **Sites.Read.All** (Application)
- **Directory.Read.All** (Application)

### SharePoint Permissions

- **Full Control** on SharePoint Online tenant
- **Sites.FullControl.All** for comprehensive site management

## 💡 Usage Examples

### Example 1: Basic Setup

```powershell
# Step 1: Create app registration
.\setup-spo-app-registration.ps1 -AppName "MySPOManager" -TenantId "12345678-1234-1234-1234-123456789012"

# Step 2: Disable access requests
$password = ConvertTo-SecureString "YourCertPassword" -AsPlainText -Force
.\updated-disable-access-requests.ps1 -TenantUrl "https://contoso.sharepoint.com" -AppId "87654321-4321-4321-4321-210987654321" -CertificatePath "C:\Certificates\MySPOManager.pfx" -CertificatePassword $password
```

### Example 2: Test Run with WhatIf

```powershell
# Preview changes without applying them
.\updated-disable-access-requests.ps1 -TenantUrl "https://contoso.sharepoint.com" -AppId "87654321-4321-4321-4321-210987654321" -CertificatePath "C:\Certificates\MySPOManager.pfx" -CertificatePassword $password -WhatIf
```

### Example 3: Custom Certificate Validity

```powershell
# Create app with 3-year certificate validity
.\setup-spo-app-registration.ps1 -AppName "MySPOManager" -TenantId "12345678-1234-1234-1234-123456789012" -CertificateValidityYears 3
```

## 🔒 Security Best Practices

### Certificate Security

- **Store certificates securely** using Windows Certificate Store or Azure Key Vault
- **Use strong passwords** for certificate protection
- **Regularly rotate certificates** before expiration
- **Limit certificate access** to authorized personnel only

### App Registration Security

- **Use principle of least privilege** for API permissions
- **Regularly review and audit** app permissions
- **Monitor app usage** through Azure AD logs
- **Implement conditional access** policies if needed

### Operational Security

- **Run scripts from secure environments** only
- **Use PowerShell execution policies** appropriately
- **Maintain audit logs** of all script executions
- **Test in non-production environments** first

## 🐛 Troubleshooting Guide

### Common Issues and Solutions

#### Issue: "Certificate not found" error

**Solution:**
```powershell
# Verify certificate path and permissions
Test-Path "C:\path\to\certificate.pfx"
```

#### Issue: "Insufficient permissions" error

**Solutions:**
1. Ensure admin consent has been granted
2. Verify user has appropriate SharePoint admin rights
3. Check app registration permissions in Azure Portal

#### Issue: "PnP PowerShell connection failed"

**Solution:**
```powershell
# Clear any existing connections and retry
Disconnect-PnPOnline
Connect-PnPOnline -Url $TenantUrl -ClientId $AppId -CertificatePath $CertificatePath -CertificatePassword $CertificatePassword
```

#### Issue: "Graph API rate limiting"

**Solution:**
- The script includes automatic retry logic
- For large tenants, consider running during off-peak hours
- Monitor script progress and pause if needed

### Logging and Diagnostics

Both scripts provide detailed logging:

- **Setup script logs**: Application creation, certificate generation, permission configuration
- **Disable script logs**: Site processing, errors, summary statistics
- **Log locations**: Configurable via parameters (default: script directory)

### Validation Steps

```powershell
# Verify app registration
Get-MgApplication -Filter "displayName eq 'YourAppName'"

# Check certificate installation
Get-ChildItem Cert:\CurrentUser\My | Where-Object {$_.Subject -like "*YourAppName*"}

# Validate SharePoint connection
Connect-PnPOnline -Url "https://yourtenant.sharepoint.com" -ClientId "your-app-id" -CertificatePath "path\to\cert.pfx" -CertificatePassword $password
Get-PnPTenantSite
```

## 📊 Monitoring and Maintenance

### Regular Maintenance Tasks

1. **Certificate Renewal**: Monitor certificate expiration dates
2. **Permission Audits**: Review app permissions quarterly
3. **Log Analysis**: Regularly check execution logs for issues
4. **Performance Monitoring**: Track script execution times

### Health Checks

```powershell
# Check certificate expiration
Get-ChildItem Cert:\CurrentUser\My | Where-Object {$_.Subject -like "*YourAppName*"} | Select-Object Subject, NotAfter

# Verify app registration status
Get-MgApplication -ApplicationId "your-app-id" | Select-Object DisplayName, AppId, CreatedDateTime
```

## 📚 Additional Resources

- [Microsoft Graph API Documentation](https://docs.microsoft.com/en-us/graph/)
- [PnP PowerShell Documentation](https://pnp.github.io/powershell/)
- [SharePoint Online Management Shell](https://docs.microsoft.com/en-us/powershell/sharepoint/sharepoint-online/connect-sharepoint-online)
- [Azure AD App Registration Best Practices](https://docs.microsoft.com/en-us/azure/active-directory/develop/security-best-practices-for-app-registration)

## 🤝 Contributing

Contributions are welcome! Please feel free to submit issues, feature requests, or pull requests.

## 📄 License

This project is provided as-is for educational and administrative purposes. Please review and test thoroughly before using in production environments.

## ⚠️ Disclaimer

These scripts modify SharePoint Online settings across your entire tenant. Always:

- Test in a development environment first
- Have a rollback plan ready
- Ensure you have proper backups
- Understand the impact on your users
- Follow your organization's change management processes
