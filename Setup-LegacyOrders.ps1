<#
.SYNOPSIS
    Sets up the LegacyOrders lab so participants only write source code.

.DESCRIPTION
    Creates, in this order:
      1. The folder structure.
      2. Every configuration and infrastructure file: global.json, .gitignore, .graphifyignore,
         docker-compose.yml, database/seed-data.sql, the API project file, appsettings*.json,
         launchSettings.json, and the React project files (package.json, .env, index.html, App.css).
      3. LegacyOrders.sln with the API project, and a local tool manifest with dotnet-ef 6.0.36.
      4. The SQL Server container. The script waits until SQL Server accepts logins.

    It does NOT create any C# or React source file. Participants paste those from
    LegacyOrders-SourceCode.md, following the lab guide.

.PARAMETER Root
    Folder to create. Default: .\LegacyOrders under the current folder.

.PARAMETER SkipDotnet
    Don't create the solution or install the local dotnet-ef tool.

.PARAMETER SkipDatabase
    Don't start the SQL Server container.

.PARAMETER ResetDatabase
    Delete the existing legacyorders-sql container and its data volume first, then start a fresh one.

.PARAMETER Force
    Allow running against a folder that already has files. Configuration files are overwritten;
    source files are left alone.

.EXAMPLE
    ./Setup-LegacyOrders.ps1

.EXAMPLE
    ./Setup-LegacyOrders.ps1 -Root C:\Labs\LegacyOrders -ResetDatabase
#>
[CmdletBinding()]
param(
    [string] $Root = (Join-Path (Get-Location) 'LegacyOrders'),
    [switch] $SkipDotnet,
    [switch] $SkipDatabase,
    [switch] $ResetDatabase,
    [switch] $Force
)

$ErrorActionPreference = 'Stop'
$env:DOTNET_NOLOGO = '1'
$env:DOTNET_CLI_TELEMETRY_OPTOUT = '1'
$Root = [System.IO.Path]::GetFullPath($Root)

$SqlContainer = 'legacyorders-sql'
$SqlVolume    = 'legacyorders_legacyorders-sqldata'
$SaPassword   = 'Legacy#Passw0rd2024'   # Same value as docker-compose.yml and appsettings.json (a legacy habit fixed in Part 2)
$EfVersion    = '6.0.36'

function Write-Step([string] $Text) { Write-Host "`n== $Text" -ForegroundColor Cyan }
function Write-Ok([string] $Text)   { Write-Host "   [ok] $Text" -ForegroundColor Green }
function Assert-Exit([string] $Message) { if ($LASTEXITCODE -ne 0) { throw $Message } }

# Runs a native command with all output discarded and returns $true on exit code 0.
# (Windows PowerShell 5.1 turns redirected native stderr into errors when ErrorActionPreference is Stop.)
function Invoke-Quiet([scriptblock] $Command) {
    $previous = $ErrorActionPreference
    $ErrorActionPreference = 'Continue'
    try { & $Command *> $null } finally { $ErrorActionPreference = $previous }
    return ($LASTEXITCODE -eq 0)
}

# Writes UTF-8 without BOM (a BOM would break client/.env) and ends the file with a newline.
function Write-LabFile([string] $RelativePath, [string] $Content) {
    $path = Join-Path $Root $RelativePath
    $dir  = Split-Path $path -Parent
    if (-not (Test-Path $dir)) { New-Item -ItemType Directory -Path $dir -Force | Out-Null }
    [System.IO.File]::WriteAllText($path, $Content + "`n", (New-Object System.Text.UTF8Encoding $false))
    Write-Ok $RelativePath
}

# ---------------------------------------------------------------------------------------------
Write-Step '1/5 Pre-flight checks'

if (-not (Get-Command dotnet -ErrorAction SilentlyContinue)) { throw 'dotnet was not found. Install the .NET 6 SDK 6.0.428.' }
$sdk6 = dotnet --list-sdks | Where-Object { $_ -match '^6\.0\.(\d)\d\d ' -and [int]$Matches[1] -ge 4 }
if (-not $sdk6) { throw 'No .NET 6 SDK 6.0.4xx found (dotnet --list-sdks). Install SDK 6.0.428 from the .NET 6.0 download archive.' }
Write-Ok ".NET 6 SDK found: $(($sdk6 | Select-Object -First 1).Split(' ')[0])"

if (-not $SkipDatabase) {
    if (-not (Get-Command docker -ErrorAction SilentlyContinue)) { throw 'docker was not found. Install and start Docker Desktop.' }
    if (-not (Invoke-Quiet { docker info })) { throw 'Docker Desktop is not running. Start it and run this script again.' }
    Write-Ok 'Docker Desktop is running'
}

if (Get-Command node -ErrorAction SilentlyContinue) { Write-Ok "Node.js $(node -v)" }
else { Write-Warning 'Node.js not found. You need Node.js 20 or 22 LTS for the React client (Step 7).' }

if ((Test-Path $Root) -and -not $Force) {
    if (Get-ChildItem -Path $Root -Recurse -File -Force -ErrorAction SilentlyContinue | Select-Object -First 1) {
        throw "'$Root' already contains files. Use another -Root, empty the folder, or add -Force."
    }
}

# ---------------------------------------------------------------------------------------------
Write-Step "2/5 Creating folders under $Root"

$folders = @(
    'src/LegacyOrders.Api/Properties',
    'src/LegacyOrders.Api/Controllers',
    'src/LegacyOrders.Api/Models/Entities',
    'src/LegacyOrders.Api/Models/Dtos/Customers',
    'src/LegacyOrders.Api/Models/Dtos/Products',
    'src/LegacyOrders.Api/Models/Dtos/Orders',
    'src/LegacyOrders.Api/Data/Configurations',
    'src/LegacyOrders.Api/Migrations',
    'src/LegacyOrders.Api/Repositories/Interfaces',
    'src/LegacyOrders.Api/Repositories/Implementations',
    'src/LegacyOrders.Api/Services/Interfaces',
    'src/LegacyOrders.Api/Services/Implementations',
    'src/LegacyOrders.Api/Validators/Customers',
    'src/LegacyOrders.Api/Validators/Products',
    'src/LegacyOrders.Api/Validators/Orders',
    'src/LegacyOrders.Api/Mappings',
    'src/LegacyOrders.Api/Middleware',
    'src/LegacyOrders.Api/Exceptions',
    'database',
    'client/public',
    'client/src/components',
    'client/src/pages',
    'client/src/services'
)
foreach ($folder in $folders) { New-Item -ItemType Directory -Path (Join-Path $Root $folder) -Force | Out-Null }
Write-Ok "$($folders.Count) folders"

# ---------------------------------------------------------------------------------------------
Write-Step '3/5 Writing configuration and infrastructure files'

Write-LabFile 'global.json' @'
{
  "sdk": {
    "version": "6.0.400",
    "rollForward": "latestFeature"
  }
}
'@

Write-LabFile '.gitignore' @'
# .NET build output
bin/
obj/
*.user
.vs/

# React client
client/node_modules/
client/build/

# Graphify output (rebuilt on demand) and the saved legacy baseline graph
graphify-out/
graphify-baseline/

# OS / editor
.DS_Store
Thumbs.db
.vscode/
'@

Write-LabFile '.graphifyignore' @'
bin/
obj/
client/node_modules/
client/build/
graphify-out/
graphify-baseline/
'@

Write-LabFile 'docker-compose.yml' @'
name: legacyorders

services:
  sqlserver:
    image: mcr.microsoft.com/mssql/server:2022-latest
    container_name: legacyorders-sql
    environment:
      ACCEPT_EULA: "Y"
      MSSQL_SA_PASSWORD: "Legacy#Passw0rd2024"
    ports:
      - "1433:1433"
    volumes:
      - legacyorders-sqldata:/var/opt/mssql

volumes:
  legacyorders-sqldata:
'@

Write-LabFile 'database/seed-data.sql' @'
/* =============================================================================
   LegacyOrders – seed data
   -----------------------------------------------------------------------------
   Populates the LegacyOrdersDb database with sample customers, products and
   orders.

   * Run it AFTER the InitialCreate migration has created the tables
     (lab guide Step 6: dotnet ef database update --project src/LegacyOrders.Api).
   * On an empty database the IDs are predictable: customers 1-3, products 1-6,
     orders 1-3 (INSERT ... SELECT ... ORDER BY fixes the identity order).
   * Safe to run more than once: rows are matched on their natural keys
     (customer Email, product Sku, OrderNumber) and are only inserted if missing.
   * Customers and products are the same as DbSeeder.cs, so the two never
     duplicate each other. DbSeeder skips seeding when the tables already have rows.
   * Sample orders reserve stock exactly like OrderService does
     (Products.StockQuantity is reduced by the ordered quantity).
   * Everything runs in one transaction: either all of it is applied or none.
   ============================================================================= */

USE LegacyOrdersDb;
GO

SET NOCOUNT ON;
SET XACT_ABORT ON;

IF OBJECT_ID(N'dbo.Customers') IS NULL OR OBJECT_ID(N'dbo.Products') IS NULL
   OR OBJECT_ID(N'dbo.Orders') IS NULL OR OBJECT_ID(N'dbo.OrderItems') IS NULL
BEGIN
    THROW 50001, N'LegacyOrders tables not found. Apply the InitialCreate migration first.', 1;
END;

DECLARE @Now datetime2 = SYSDATETIME();

BEGIN TRANSACTION;

/* ---------------------------------------------------------------------------
   1. Customers (matched on Email)
   --------------------------------------------------------------------------- */
INSERT INTO dbo.Customers
    (FirstName, LastName, Email, Phone, AddressLine1, City, PostalCode, Country, CreatedOn, ModifiedOn)
SELECT v.FirstName, v.LastName, v.Email, v.Phone, v.AddressLine1, v.City, v.PostalCode, v.Country, @Now, NULL
FROM (VALUES
    (1, N'Asha',   N'Rao',    N'asha.rao@example.com',      N'+44 20 7946 0001', N'12 High Street',  N'London',     N'EC1A 1BB', N'United Kingdom'),
    (2, N'Daniel', N'Okafor', N'daniel.okafor@example.com', N'+44 161 496 0002', N'8 Mill Lane',     N'Manchester', N'M1 1AE',   N'United Kingdom'),
    (3, N'Mei',    N'Chen',   N'mei.chen@example.com',      N'+65 6123 0003',    N'21 Orchard Road', N'Singapore',  N'238801',   N'Singapore')
) AS v (Seq, FirstName, LastName, Email, Phone, AddressLine1, City, PostalCode, Country)
WHERE NOT EXISTS (SELECT 1 FROM dbo.Customers c WHERE c.Email = v.Email)
ORDER BY v.Seq;

PRINT CONCAT(N'Customers inserted: ', @@ROWCOUNT);

/* ---------------------------------------------------------------------------
   2. Products (matched on Sku). The webcam is inactive (soft-deleted).
   --------------------------------------------------------------------------- */
INSERT INTO dbo.Products
    (Name, Sku, Description, Category, Price, StockQuantity, IsActive, CreatedOn, ModifiedOn)
SELECT v.Name, v.Sku, v.Description, v.Category, v.Price, v.StockQuantity, v.IsActive, @Now, NULL
FROM (VALUES
    (1, N'Wireless Keyboard',        N'KB-1001', N'Compact wireless keyboard', N'Accessories',  49.99, 120, CAST(1 AS bit)),
    (2, N'Optical Mouse',            N'MS-2001', N'Ergonomic optical mouse',   N'Accessories',  19.99, 200, CAST(1 AS bit)),
    (3, N'27-inch Monitor',          N'MN-3001', N'27-inch QHD monitor',       N'Displays',    279.00,  35, CAST(1 AS bit)),
    (4, N'USB-C Dock',               N'DK-4001', N'USB-C docking station',     N'Accessories', 129.50,  60, CAST(1 AS bit)),
    (5, N'Noise-Cancelling Headset', N'HS-5001', N'Over-ear headset',          N'Audio',       159.00,  40, CAST(1 AS bit)),
    (6, N'Legacy Webcam',            N'WC-6001', N'Discontinued 720p webcam',  N'Video',        29.00,   0, CAST(0 AS bit))
) AS v (Seq, Name, Sku, Description, Category, Price, StockQuantity, IsActive)
WHERE NOT EXISTS (SELECT 1 FROM dbo.Products p WHERE p.Sku = v.Sku)
ORDER BY v.Seq;

PRINT CONCAT(N'Products inserted: ', @@ROWCOUNT);

/* ---------------------------------------------------------------------------
   3. Sample orders (matched on OrderNumber)
      Status: 0 = Pending, 1 = Confirmed, 2 = Shipped, 3 = Delivered, 4 = Cancelled
   --------------------------------------------------------------------------- */
DECLARE @SeedOrders TABLE
(
    OrderNumber   nvarchar(40)  NOT NULL PRIMARY KEY,
    CustomerEmail nvarchar(256) NOT NULL,
    Status        int           NOT NULL,
    Notes         nvarchar(500) NULL,
    DaysAgo       int           NOT NULL
);

INSERT INTO @SeedOrders (OrderNumber, CustomerEmail, Status, Notes, DaysAgo)
VALUES
    (N'ORD-SEED-0001', N'asha.rao@example.com',      3, N'Seed order - delivered', 10),
    (N'ORD-SEED-0002', N'daniel.okafor@example.com', 1, N'Seed order - confirmed',  3),
    (N'ORD-SEED-0003', N'mei.chen@example.com',      0, N'Seed order - pending',    0);

DECLARE @SeedItems TABLE
(
    OrderNumber nvarchar(40) NOT NULL,
    Sku         nvarchar(50) NOT NULL,
    Quantity    int          NOT NULL,
    PRIMARY KEY (OrderNumber, Sku)
);

INSERT INTO @SeedItems (OrderNumber, Sku, Quantity)
VALUES
    (N'ORD-SEED-0001', N'KB-1001', 2),
    (N'ORD-SEED-0001', N'MS-2001', 1),
    (N'ORD-SEED-0002', N'MN-3001', 1),
    (N'ORD-SEED-0002', N'DK-4001', 1),
    (N'ORD-SEED-0003', N'HS-5001', 2);

-- Only the orders that don't exist yet are created (and reserve stock).
DECLARE @OrdersToCreate TABLE (OrderNumber nvarchar(40) NOT NULL PRIMARY KEY);

INSERT INTO @OrdersToCreate (OrderNumber)
SELECT s.OrderNumber
FROM @SeedOrders s
WHERE NOT EXISTS (SELECT 1 FROM dbo.Orders o WHERE o.OrderNumber = s.OrderNumber);

-- Guard: every customer and active product must exist, and there must be enough stock.
IF EXISTS (
    SELECT 1
    FROM @SeedOrders s
    JOIN @OrdersToCreate t ON t.OrderNumber = s.OrderNumber
    LEFT JOIN dbo.Customers c ON c.Email = s.CustomerEmail
    WHERE c.Id IS NULL)
BEGIN
    THROW 50002, N'A customer used by the sample orders is missing.', 1;
END;

IF EXISTS (
    SELECT 1
    FROM (SELECT i.Sku, SUM(i.Quantity) AS Qty
          FROM @SeedItems i
          JOIN @OrdersToCreate t ON t.OrderNumber = i.OrderNumber
          GROUP BY i.Sku) AS need
    LEFT JOIN dbo.Products p ON p.Sku = need.Sku AND p.IsActive = 1
    WHERE p.Id IS NULL OR p.StockQuantity < need.Qty)
BEGIN
    THROW 50003, N'A product used by the sample orders is missing, inactive or out of stock.', 1;
END;

DECLARE @NewOrders TABLE (Id int NOT NULL PRIMARY KEY, OrderNumber nvarchar(40) NOT NULL);

INSERT INTO dbo.Orders (OrderNumber, CustomerId, OrderDate, Status, TotalAmount, Notes, ModifiedOn)
OUTPUT inserted.Id, inserted.OrderNumber INTO @NewOrders (Id, OrderNumber)
SELECT s.OrderNumber, c.Id, DATEADD(DAY, -s.DaysAgo, @Now), s.Status, 0, s.Notes, NULL
FROM @SeedOrders s
JOIN @OrdersToCreate t ON t.OrderNumber = s.OrderNumber
JOIN dbo.Customers c ON c.Email = s.CustomerEmail
ORDER BY s.OrderNumber;

PRINT CONCAT(N'Orders inserted: ', @@ROWCOUNT);

-- Order lines use the current product price, like OrderService.
INSERT INTO dbo.OrderItems (OrderId, ProductId, Quantity, UnitPrice, LineTotal)
SELECT n.Id, p.Id, i.Quantity, p.Price, p.Price * i.Quantity
FROM @SeedItems i
JOIN @NewOrders n ON n.OrderNumber = i.OrderNumber
JOIN dbo.Products p ON p.Sku = i.Sku;

PRINT CONCAT(N'Order items inserted: ', @@ROWCOUNT);

-- Order totals = sum of their lines.
UPDATE o
SET    o.TotalAmount = t.Total
FROM   dbo.Orders o
JOIN  (SELECT oi.OrderId, SUM(oi.LineTotal) AS Total
       FROM dbo.OrderItems oi
       JOIN @NewOrders n ON n.Id = oi.OrderId
       GROUP BY oi.OrderId) AS t ON t.OrderId = o.Id;

-- Reserve stock for the new orders.
UPDATE p
SET    p.StockQuantity = p.StockQuantity - r.Qty,
       p.ModifiedOn    = @Now
FROM   dbo.Products p
JOIN  (SELECT oi.ProductId, SUM(oi.Quantity) AS Qty
       FROM dbo.OrderItems oi
       JOIN @NewOrders n ON n.Id = oi.OrderId
       GROUP BY oi.ProductId) AS r ON r.ProductId = p.Id;

COMMIT TRANSACTION;

/* ---------------------------------------------------------------------------
   4. Summary
   --------------------------------------------------------------------------- */
SELECT N'Customers'  AS [Table], COUNT(*) AS [Rows] FROM dbo.Customers
UNION ALL SELECT N'Products',   COUNT(*) FROM dbo.Products
UNION ALL SELECT N'Orders',     COUNT(*) FROM dbo.Orders
UNION ALL SELECT N'OrderItems', COUNT(*) FROM dbo.OrderItems;

SELECT o.OrderNumber, c.FirstName + N' ' + c.LastName AS Customer, o.Status, o.TotalAmount
FROM dbo.Orders o
JOIN dbo.Customers c ON c.Id = o.CustomerId
WHERE o.OrderNumber LIKE N'ORD-SEED-%'
ORDER BY o.OrderNumber;
GO
'@

Write-LabFile 'src/LegacyOrders.Api/LegacyOrders.Api.csproj' @'
<Project Sdk="Microsoft.NET.Sdk.Web">

  <PropertyGroup>
    <TargetFramework>net6.0</TargetFramework>
    <Nullable>disable</Nullable>
    <ImplicitUsings>disable</ImplicitUsings>
    <RootNamespace>LegacyOrders.Api</RootNamespace>
  </PropertyGroup>

  <ItemGroup>
    <PackageReference Include="AutoMapper.Extensions.Microsoft.DependencyInjection" Version="12.0.1" />
    <PackageReference Include="FluentValidation.AspNetCore" Version="11.3.0" />
    <PackageReference Include="Microsoft.EntityFrameworkCore.SqlServer" Version="6.0.36" />
    <PackageReference Include="Microsoft.EntityFrameworkCore.Design" Version="6.0.36">
      <PrivateAssets>all</PrivateAssets>
      <IncludeAssets>runtime; build; native; contentfiles; analyzers; buildtransitive</IncludeAssets>
    </PackageReference>
    <PackageReference Include="Swashbuckle.AspNetCore" Version="6.5.0" />
  </ItemGroup>

</Project>
'@

Write-LabFile 'src/LegacyOrders.Api/appsettings.json' @'
{
  "ConnectionStrings": {
    "DefaultConnection": "Server=localhost,1433;Database=LegacyOrdersDb;User Id=sa;Password=Legacy#Passw0rd2024;TrustServerCertificate=True;MultipleActiveResultSets=true"
  },
  "Cors": {
    "AllowedOrigin": "http://localhost:3000"
  },
  "Email": {
    "SmtpHost": "smtp.legacy.local",
    "FromAddress": "orders@legacy.local"
  },
  "Logging": {
    "LogLevel": {
      "Default": "Information",
      "Microsoft.AspNetCore": "Warning",
      "Microsoft.EntityFrameworkCore.Database.Command": "Warning"
    }
  },
  "AllowedHosts": "*"
}
'@

Write-LabFile 'src/LegacyOrders.Api/appsettings.Development.json' @'
{
  "Logging": {
    "LogLevel": {
      "Default": "Information",
      "Microsoft.AspNetCore": "Warning"
    }
  }
}
'@

Write-LabFile 'src/LegacyOrders.Api/Properties/launchSettings.json' @'
{
  "profiles": {
    "LegacyOrders.Api": {
      "commandName": "Project",
      "dotnetRunMessages": true,
      "launchBrowser": true,
      "launchUrl": "swagger",
      "applicationUrl": "http://localhost:5080",
      "environmentVariables": {
        "ASPNETCORE_ENVIRONMENT": "Development"
      }
    }
  }
}
'@

Write-LabFile 'client/package.json' @'
{
  "name": "legacy-orders-client",
  "version": "0.1.0",
  "private": true,
  "dependencies": {
    "react": "18.2.0",
    "react-dom": "18.2.0",
    "react-router-dom": "6.4.3",
    "react-scripts": "5.0.1"
  },
  "scripts": {
    "start": "react-scripts start",
    "build": "react-scripts build"
  },
  "eslintConfig": {
    "extends": [
      "react-app"
    ]
  },
  "browserslist": {
    "production": [
      ">0.2%",
      "not dead",
      "not op_mini all"
    ],
    "development": [
      "last 1 chrome version",
      "last 1 firefox version",
      "last 1 safari version"
    ]
  }
}
'@

Write-LabFile 'client/.env' @'
REACT_APP_API_BASE_URL=http://localhost:5080/api
'@

Write-LabFile 'client/public/index.html' @'
<!DOCTYPE html>
<html lang="en">
  <head>
    <meta charset="utf-8" />
    <meta name="viewport" content="width=device-width, initial-scale=1" />
    <title>LegacyOrders</title>
  </head>
  <body>
    <noscript>You need to enable JavaScript to run this app.</noscript>
    <div id="root"></div>
  </body>
</html>
'@

Write-LabFile 'client/src/App.css' @'
body {
  margin: 0;
  font-family: Segoe UI, Roboto, Helvetica, Arial, sans-serif;
  background: #f4f5f7;
  color: #1f2933;
}

.app-header {
  display: flex;
  align-items: center;
  gap: 2rem;
  padding: 0.75rem 1.5rem;
  background: #243b53;
  color: #ffffff;
}

.app-header h1 {
  margin: 0;
  font-size: 1.25rem;
}

.app-header nav a {
  color: #d9e2ec;
  margin-right: 1rem;
  text-decoration: none;
}

.app-header nav a.active {
  color: #ffffff;
  font-weight: 600;
  border-bottom: 2px solid #ffffff;
}

main {
  padding: 1.5rem;
}

.card {
  background: #ffffff;
  border-radius: 6px;
  padding: 1rem 1.25rem;
  margin-bottom: 1.5rem;
  box-shadow: 0 1px 3px rgba(0, 0, 0, 0.08);
}

table {
  width: 100%;
  border-collapse: collapse;
}

th,
td {
  text-align: left;
  padding: 0.5rem;
  border-bottom: 1px solid #e4e7eb;
}

th {
  background: #f0f4f8;
}

form .row {
  display: flex;
  flex-wrap: wrap;
  gap: 0.75rem;
  margin-bottom: 0.75rem;
}

input,
select {
  padding: 0.4rem 0.5rem;
  border: 1px solid #bcccdc;
  border-radius: 4px;
}

button {
  padding: 0.4rem 0.9rem;
  border: none;
  border-radius: 4px;
  background: #2f80ed;
  color: #ffffff;
  cursor: pointer;
}

button.secondary {
  background: #829ab1;
}

button.danger {
  background: #d64545;
}

.error {
  background: #ffe3e3;
  color: #8a1c1c;
  padding: 0.6rem 0.8rem;
  border-radius: 4px;
  margin-bottom: 1rem;
  white-space: pre-line;
}

.muted {
  color: #829ab1;
}
'@

# ---------------------------------------------------------------------------------------------
Push-Location $Root
try {
    if ($SkipDotnet) {
        Write-Step '4/5 .NET solution and tools (skipped)'
    }
    else {
        Write-Step '4/5 .NET solution and local dotnet-ef tool'

        $version = dotnet --version
        if ($version -notmatch '^6\.0\.') { throw "global.json was not applied: dotnet --version printed $version in $Root." }
        Write-Ok "dotnet --version in the repo: $version (pinned by global.json)"

        if (-not (Test-Path 'LegacyOrders.sln')) {
            dotnet new sln -n LegacyOrders | Out-Null
            Assert-Exit 'dotnet new sln failed.'
        }
        dotnet sln LegacyOrders.sln add src/LegacyOrders.Api/LegacyOrders.Api.csproj | Out-Null
        Assert-Exit 'dotnet sln add failed.'
        Write-Ok 'LegacyOrders.sln (with LegacyOrders.Api)'

        if (-not (Test-Path '.config/dotnet-tools.json')) {
            dotnet new tool-manifest | Out-Null
            Assert-Exit 'dotnet new tool-manifest failed.'
        }
        $manifest = Get-Content '.config/dotnet-tools.json' -Raw
        if ($manifest -notmatch '"dotnet-ef"') {
            dotnet tool install dotnet-ef --version $EfVersion | Out-Null
            Assert-Exit "Installing the local dotnet-ef $EfVersion tool failed."
        }
        Write-Ok "local tool dotnet-ef $EfVersion (.config/dotnet-tools.json)"
    }

    # -----------------------------------------------------------------------------------------
    if ($SkipDatabase) {
        Write-Step '5/5 SQL Server container (skipped)'
    }
    else {
        Write-Step '5/5 SQL Server container'

        $existing = docker ps -a --filter "name=^$SqlContainer$" --format '{{.Names}}'
        if ($ResetDatabase) {
            if ($existing) { docker rm -f $SqlContainer | Out-Null }
            Invoke-Quiet { docker volume rm $SqlVolume } | Out-Null
            $existing = $null
            Write-Ok 'Removed the old container and data volume'
        }
        elseif ($existing) {
            $labels  = docker inspect $SqlContainer --format '{{json .Config.Labels}}' | ConvertFrom-Json
            $project = $labels.'com.docker.compose.project'
            if ($project -ne 'legacyorders') {
                throw "A container named '$SqlContainer' already exists but was not created by this lab's docker-compose.yml. Run again with -ResetDatabase."
            }
        }

        docker compose up -d
        Assert-Exit 'docker compose up failed.'

        Write-Host '   Waiting for SQL Server to accept logins (first start can take up to a minute)...'
        $ready = $false
        for ($i = 1; $i -le 60 -and -not $ready; $i++) {
            Start-Sleep -Seconds 2
            $ready = Invoke-Quiet { docker exec $SqlContainer /opt/mssql-tools18/bin/sqlcmd -S localhost -U sa -P $SaPassword -C -b -Q 'SELECT 1' }
        }
        if (-not $ready) {
            throw "SQL Server did not accept the sa login within 2 minutes. Check 'docker logs $SqlContainer'. If the container was created earlier with another password, run again with -ResetDatabase."
        }
        Write-Ok "SQL Server is ready on localhost,1433 (container $SqlContainer)"
    }
}
finally {
    Pop-Location
}

# ---------------------------------------------------------------------------------------------
Write-Host "`nSetup complete." -ForegroundColor Green
Write-Host "Next: open the folder in VS Code (code `"$Root`") and continue with Step 3 of the lab guide:"
Write-Host 'paste the source files F01-F56 from LegacyOrders-SourceCode.md.'
