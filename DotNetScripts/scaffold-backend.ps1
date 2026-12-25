<#
.SYNOPSIS
    Idempotent ASP.NET Core backend scaffolding script.
.DESCRIPTION
    Run this script from the project root (where Controllers/ and *.csproj live).
    It detects the project name from *.csproj (or the current folder name),
    creates missing folders, and generates missing boilerplate files without
    overwriting anything that already exists.
#>

$ErrorActionPreference = "Stop"
$root = (Get-Location).Path

# 1. Detect Project Name
$csproj = Get-ChildItem -Path $root -Filter "*.csproj" -File | Select-Object -First 1
if ($csproj) {
    $projectName = $csproj.BaseName
} else {
    $projectName = Split-Path -Path $root -Leaf
}

Write-Host "Detected Project Name: $projectName" -ForegroundColor Cyan
Write-Host "Target Root: $root" -ForegroundColor Cyan
Write-Host ""

# 2. Directories to ensure
$directories = @(
    "BackgroundServices",
    "Common\Constants",
    "Common\Enums",
    "Common\Responses",
    "Controllers",
    "Data",
    "Exceptions",
    "Helper\Implementations",
    "Helper\Interfaces",
    "Middlewares",
    "Models\Entities",
    "Models\DTOs",
    "Models\DTOs\UserDto",
    "Properties",
    "Repository\Implementations",
    "Repository\Interfaces",
    "Services\Implementations",
    "Services\Interfaces"
)

foreach ($dir in $directories) {
    $fullDir = Join-Path $root $dir
    if (-not (Test-Path $fullDir)) {
        New-Item -ItemType Directory -Path $fullDir -Force | Out-Null
        Write-Host "[CREATED DIR ] $dir" -ForegroundColor Green
    } else {
        Write-Host "[SKIPPED DIR ] $dir" -ForegroundColor DarkGray
    }
}

Write-Host ""

# 3. File Templates
$files = @{
    "Common\Constants\ResponseMessages.cs" = @"
namespace $projectName.Common.Constants
{
    public static class ResponseMessages
    {
        public const string InvalidUserId = "Invalid user ID.";
        public const string CreatedSuccessfully = "Created successfully.";
        public const string UpdatedSuccessfully = "Updated successfully.";
        public const string DeletedSuccessfully = "Deleted successfully.";
        public const string NotFound = "Resource not found.";
        public const string Unauthorized = "Unauthorized access.";
        public const string BadRequest = "Bad request.";
    }
}
"@

    "Common\Responses\ApiResponse.cs" = @"
namespace $projectName.Common.Responses
{
    public class ApiResponse<T>
    {
        public bool Success { get; set; }
        public string Message { get; set; }
        public T? Data { get; set; }
    }
}
"@

    "Common\Responses\ApiResponseFactory.cs" = @"
namespace $projectName.Common.Responses
{
    public class ApiResponseFactory
    {
        public static ApiResponse<T> SuccessResponse<T>(T data, string message = "Request successful")
        {
            return new ApiResponse<T>
            {
                Success = true,
                Message = message,
                Data = data
            };
        }

        public static ApiResponse<T> ErrorResponse<T>(string message, T? data = default)
        {
            return new ApiResponse<T>
            {
                Success = false,
                Message = message,
                Data = data
            };
        }
    }
}
"@

    "Data\AppDbContext.cs" = @"
using Microsoft.EntityFrameworkCore;

namespace $projectName.Data
{
    public class AppDbContext : DbContext
    {
        public AppDbContext(DbContextOptions<AppDbContext> options) : base(options)
        {
        }

        protected override void OnModelCreating(ModelBuilder modelBuilder)
        {
            base.OnModelCreating(modelBuilder);
        }
    }
}
"@

    "Exceptions\BadRequestException.cs" = @"
namespace $projectName.Exceptions
{
    public class BadRequestException : Exception
    {
        public BadRequestException(string message) : base(message)
        {
        }
    }
}
"@

    "Exceptions\ConflictException.cs" = @"
namespace $projectName.Exceptions
{
    public class ConflictException : Exception
    {
        public ConflictException(string message) : base(message)
        {
        }
    }
}
"@

    "Exceptions\NotFoundException.cs" = @"
namespace $projectName.Exceptions
{
    public class NotFoundException : Exception
    {
        public NotFoundException(string message) : base(message)
        {
        }
    }
}
"@

    "Helper\Interfaces\IJwtHelper.cs" = @"
using $projectName.Models.DTOs.UserDto;

namespace $projectName.Helper.Interfaces
{
    public interface IJwtHelper
    {
        string GenerateAccessJwtToken(UserResponseDto user, TimeSpan expiry);
        string GenerateRefreshJwtToken(UserResponseDto user, TimeSpan expiry);
        Guid ValidateRefreshToken(string refreshToken);
    }
}
"@

    "Helper\Implementations\JwtHelper.cs" = @"
using $projectName.Common.Constants;
using $projectName.Helper.Interfaces;
using $projectName.Models.DTOs.UserDto;
using Microsoft.IdentityModel.Tokens;
using System.IdentityModel.Tokens.Jwt;
using System.Security.Claims;
using System.Text;

namespace $projectName.Helper.Implementations
{
    public class JwtHelper : IJwtHelper
    {
        private readonly IConfiguration _configuration;

        public JwtHelper(IConfiguration configuration)
        {
            _configuration = configuration;
        }

        public string GenerateAccessJwtToken(UserResponseDto user, TimeSpan expiry)
        {
            var claims = new List<Claim>
            {
                new Claim(JwtRegisteredClaimNames.Sub, user.Id.ToString()),
                new Claim(JwtRegisteredClaimNames.Email, user.Email),
                new Claim(ClaimTypes.Role, user.Role),
            };

            var key = new SymmetricSecurityKey(Encoding.UTF8.GetBytes(_configuration["Jwt:Key"]!));

            var credentials = new SigningCredentials(
                key,
                SecurityAlgorithms.HmacSha256
            );

            var token = new JwtSecurityToken(
                issuer: _configuration["Jwt:Issuer"],
                audience: _configuration["Jwt:Audience"],
                claims: claims,
                expires: DateTime.UtcNow.Add(expiry),
                signingCredentials: credentials
            );

            return new JwtSecurityTokenHandler().WriteToken(token);
        }

        public string GenerateRefreshJwtToken(UserResponseDto user, TimeSpan expiry)
        {
            var claims = new List<Claim>
            {
                new Claim(JwtRegisteredClaimNames.Sub, user.Id.ToString()),
            };

            var key = new SymmetricSecurityKey(Encoding.UTF8.GetBytes(_configuration["Jwt:Key"]!));

            var credentials = new SigningCredentials(
                key,
                SecurityAlgorithms.HmacSha256
            );

            var token = new JwtSecurityToken(
                issuer: _configuration["Jwt:Issuer"],
                audience: _configuration["Jwt:Audience"],
                claims: claims,
                expires: DateTime.UtcNow.Add(expiry),
                signingCredentials: credentials
            );

            return new JwtSecurityTokenHandler().WriteToken(token);
        }

        public Guid ValidateRefreshToken(string refreshToken)
        {
            var tokenHandler = new JwtSecurityTokenHandler
            {
                MapInboundClaims = false
            };

            var validationParameters = new TokenValidationParameters
            {
                ValidateIssuer = true,
                ValidIssuer = _configuration["Jwt:Issuer"],

                ValidateAudience = true,
                ValidAudience = _configuration["Jwt:Audience"],

                ValidateIssuerSigningKey = true,
                IssuerSigningKey = new SymmetricSecurityKey(
                    Encoding.UTF8.GetBytes(_configuration["Jwt:Key"]!)),

                ValidateLifetime = true,
                ClockSkew = TimeSpan.Zero
            };

            var principal = tokenHandler.ValidateToken(
                refreshToken,
                validationParameters,
                out SecurityToken validatedToken);

            var userId = principal.FindFirst(JwtRegisteredClaimNames.Sub)?.Value;

            Console.WriteLine(`$"Sub Claim = {userId}");

            if (!Guid.TryParse(userId, out var parsedUserId))
            {
                throw new SecurityTokenException(ResponseMessages.InvalidUserId);
            }

            return parsedUserId;
        }
    }
}
"@

    "Helper\Interfaces\IPasswordHasher.cs" = @"
namespace $projectName.Helper.Interfaces
{
    public interface IPasswordHasher
    {
        string HashPassword(string password);
        bool VerifyPassword(string password, string hashedPassword);
    }
}
"@

    "Helper\Implementations\PasswordHasher.cs" = @"
using $projectName.Helper.Interfaces;

namespace $projectName.Helper.Implementations
{
    public class PasswordHasher : IPasswordHasher
    {
        public string HashPassword(string password)
        {
            var passwordHash = BCrypt.Net.BCrypt.HashPassword(password);
            return passwordHash;
        }

        public bool VerifyPassword(string password, string hashedPassword)
        {
            var isPasswordValid = BCrypt.Net.BCrypt.Verify(password, hashedPassword);
            return isPasswordValid;
        }
    }
}
"@

    "Middlewares\ExceptionMiddleware.cs" = @"
using $projectName.Exceptions;
using Microsoft.EntityFrameworkCore;

namespace $projectName.Middlewares
{
    public class ExceptionMiddleware
    {
        private readonly RequestDelegate _next;

        public ExceptionMiddleware(RequestDelegate next)
        {
            Console.WriteLine("no errors yet");
            _next = next;
        }

        public async Task InvokeAsync(HttpContext context)
        {
            Console.WriteLine("ExceptionMiddleware invoked");
            try
            {
                await _next(context);
            }
            catch (Exception ex)
            {
                switch (ex)
                {
                    case NotFoundException notFoundException:
                        context.Response.StatusCode = StatusCodes.Status404NotFound;
                        await context.Response.WriteAsJsonAsync(new { message = notFoundException.Message });
                        break;

                    case BadRequestException badRequestException:
                        context.Response.StatusCode = StatusCodes.Status400BadRequest;
                        await context.Response.WriteAsJsonAsync(new { message = badRequestException.Message });
                        break;

                    case UnauthorizedAccessException unauthorizedException:
                        context.Response.StatusCode = StatusCodes.Status401Unauthorized;
                        await context.Response.WriteAsJsonAsync(new { message = unauthorizedException.Message });
                        break;

                    case ConflictException:
                        context.Response.StatusCode = StatusCodes.Status409Conflict;
                        await context.Response.WriteAsJsonAsync(new { message = ex.Message });
                        break;

                    case DbUpdateConcurrencyException:
                        context.Response.StatusCode = StatusCodes.Status409Conflict;
                        await context.Response.WriteAsJsonAsync(new { message = "The record you attempted to edit was modified by another user after you got the original value. The edit operation was canceled." });
                        break;

                    case DbUpdateException:
                        context.Response.StatusCode = StatusCodes.Status400BadRequest;
                        await context.Response.WriteAsJsonAsync(new { message = ex.Message });
                        break;

                    default:
                        context.Response.StatusCode = StatusCodes.Status500InternalServerError;
                        await context.Response.WriteAsJsonAsync(new { message = ex.Message });
                        break;
                }
            }
        }
    }
}
"@

    "Models\DTOs\UserDto\UserResponseDto.cs" = @"
namespace $projectName.Models.DTOs.UserDto
{
    public class UserResponseDto
    {
        public Guid Id { get; set; }
        public string Name { get; set; } = string.Empty;
        public string Email { get; set; } = string.Empty;
        public string Role { get; set; } = string.Empty;
        public string PhoneNumber { get; set; } = string.Empty;
    }
}
"@

    "Models\DTOs\UserDto\CreateUserDto.cs" = @"
namespace $projectName.Models.DTOs.UserDto
{
    public class CreateUserDto
    {
        public string Name { get; set; } = string.Empty;
        public string Email { get; set; } = string.Empty;
        public string Password { get; set; } = string.Empty;
        public string Role { get; set; } = string.Empty;
        public string PhoneNumber { get; set; } = string.Empty;
    }
}
"@

    "Models\DTOs\UserDto\UpdateUserDto.cs" = @"
namespace $projectName.Models.DTOs.UserDto
{
    public class UpdateUserDto
    {
        public string? Name { get; set; }
        public string? Email { get; set; }
        public string? Role { get; set; }
        public string? PhoneNumber { get; set; }
    }
}
"@

    "Dockerfile" = @"
FROM mcr.microsoft.com/dotnet/sdk:10.0 AS build
WORKDIR /src
COPY ["$projectName.csproj", "./"]
RUN dotnet restore "$projectName.csproj"
COPY . .
RUN dotnet publish "$projectName.csproj" -c Release -o /app/publish

FROM mcr.microsoft.com/dotnet/aspnet:10.0 AS final
WORKDIR /app
COPY --from=build /app/publish .
ENTRYPOINT ["dotnet", "$projectName.dll"]
"@

    ".gitignore" = @"
bin/
obj/
.vs/
.vscode/
.env
*.user
*.suo
*.log
"@

    ".env" = @"
ConnectionStrings__DefaultConnection=Host=localhost;Port=5432;Database=app_db;Username=postgres;Password=postgres
Jwt__Key=your-super-secret-jwt-key-change-this-in-production
Jwt__Issuer=$projectName
Jwt__Audience=$projectName
"@
}

foreach ($relPath in $files.Keys) {
    $fullPath = Join-Path $root $relPath
    if (-not (Test-Path $fullPath)) {
        $parentDir = Split-Path -Path $fullPath -Parent
        if (-not (Test-Path $parentDir)) {
            New-Item -ItemType Directory -Path $parentDir -Force | Out-Null
        }
        Set-Content -Path $fullPath -Value $files[$relPath] -Encoding UTF8
        Write-Host "[CREATED FILE] $relPath" -ForegroundColor Green
    } else {
        Write-Host "[SKIPPED FILE] $relPath" -ForegroundColor DarkGray
    }
}

Write-Host ""
Write-Host "Scaffolding complete for '$projectName'." -ForegroundColor Cyan

# 4. Install required NuGet packages
if ($csproj) {
    Write-Host ""
    Write-Host "Installing required NuGet packages..." -ForegroundColor Cyan
    $packages = @(
        "Npgsql.EntityFrameworkCore.PostgreSQL",
        "Microsoft.EntityFrameworkCore.Design",
        "Microsoft.EntityFrameworkCore.Tools",
        "Microsoft.AspNetCore.Authentication.JwtBearer",
        "BCrypt.Net-Next",
        "DotNetEnv",
        "Swashbuckle.AspNetCore",
        "Swashbuckle.AspNetCore.SwaggerUI"
    )
    foreach ($pkg in $packages) {
        dotnet add $csproj.FullName package $pkg
    }
} else {
    Write-Host ""
    Write-Host "[SKIPPED PACKAGES] No *.csproj file found in $root." -ForegroundColor Yellow
}

# 5. Configure Swagger in Program.cs instead of OpenAPI
$programCs = Join-Path $root "Program.cs"
if (Test-Path $programCs) {
    $content = Get-Content -Path $programCs -Raw
    if ($content -match "AddSwaggerGen") {
        Write-Host "[SKIPPED Program.cs] Swagger already configured." -ForegroundColor DarkGray
    } else {
        $content = $content -replace 'builder\.Services\.AddOpenApi\(\);', "builder.Services.AddEndpointsApiExplorer();`r`nbuilder.Services.AddSwaggerGen();"
        $content = $content -replace 'app\.MapOpenApi\(\);', "app.UseSwagger();`r`napp.UseSwaggerUI();"
        Set-Content -Path $programCs -Value $content -Encoding UTF8 -NoNewline
        Write-Host "[UPDATED Program.cs] Configured Swagger instead of OpenAPI." -ForegroundColor Green
    }
} else {
    Write-Host "[SKIPPED Program.cs] Program.cs not found." -ForegroundColor DarkGray
}

# 6. Include folders in *.csproj so empty folders appear as solid folders in Visual Studio
if ($csproj) {
    [xml]$csprojXml = Get-Content -Path $csproj.FullName -Raw
    $existingFolders = @()
    foreach ($ig in $csprojXml.Project.ItemGroup) {
        if ($ig.Folder) {
            foreach ($f in $ig.Folder) {
                $existingFolders += ($f.Include -replace '/', '\').TrimEnd('\')
            }
        }
    }

    $foldersToAdd = @()
    foreach ($dir in $directories) {
        $normalized = ($dir -replace '/', '\').TrimEnd('\')
        if ($existingFolders -notcontains $normalized) {
            $foldersToAdd += "$normalized\"
        }
    }

    if ($foldersToAdd.Count -gt 0) {
        $folderGroup = $csprojXml.Project.ItemGroup | Where-Object { $_.Folder } | Select-Object -First 1
        if (-not $folderGroup) {
            $folderGroup = $csprojXml.CreateElement("ItemGroup")
            $csprojXml.Project.AppendChild($folderGroup) | Out-Null
        }
        foreach ($folderInclude in $foldersToAdd) {
            $folderEl = $csprojXml.CreateElement("Folder")
            $folderEl.SetAttribute("Include", $folderInclude)
            $folderGroup.AppendChild($folderEl) | Out-Null
        }
        $csprojXml.Save($csproj.FullName)
        Write-Host "[UPDATED csproj ] Added $($foldersToAdd.Count) folder(s) to $($csproj.Name)." -ForegroundColor Green
    } else {
        Write-Host "[SKIPPED csproj ] All folders already included in $($csproj.Name)." -ForegroundColor DarkGray
    }
}
