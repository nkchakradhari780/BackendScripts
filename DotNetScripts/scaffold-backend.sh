#!/usr/bin/env bash
set -euo pipefail

ROOT="$(pwd)"

# 1. Detect Project Name from *.csproj (fallback to current folder name)
CSPROJ_FILE=$(find "$ROOT" -maxdepth 1 -name "*.csproj" -print -quit)
if [[ -n "$CSPROJ_FILE" ]]; then
    PROJECT_NAME="$(basename "$CSPROJ_FILE" .csproj)"
else
    PROJECT_NAME="$(basename "$ROOT")"
fi

echo "Detected Project Name: $PROJECT_NAME"
echo "Target Root: $ROOT"
echo ""

# 2. Directories to ensure
DIRECTORIES=(
    "BackgroundServices"
    "Common/Constants"
    "Common/Enums"
    "Common/Responses"
    "Controllers"
    "Data"
    "Exceptions"
    "Helper/Implementations"
    "Helper/Interfaces"
    "Middlewares"
    "Models/Entities"
    "Models/DTOs"
    "Models/DTOs/UserDto"
    "Properties"
    "Repository/Implementations"
    "Repository/Interfaces"
    "Services/Implementations"
    "Services/Interfaces"
)

for dir in "${DIRECTORIES[@]}"; do
    if [[ ! -d "$ROOT/$dir" ]]; then
        mkdir -p "$ROOT/$dir"
        echo "[CREATED DIR ] $dir"
    else
        echo "[SKIPPED DIR ] $dir"
    fi
done

echo ""

# Helper function to create file only if it does not exist
create_file() {
    local rel_path="$1"
    local full_path="$ROOT/$rel_path"

    if [[ ! -f "$full_path" ]]; then
        mkdir -p "$(dirname "$full_path")"
        cat > "$full_path"
        echo "[CREATED FILE] $rel_path"
    else
        # Consume stdin so heredoc doesn't leak
        cat > /dev/null
        echo "[SKIPPED FILE] $rel_path"
    fi
}

# 3. File Templates
create_file "Common/Constants/ResponseMessages.cs" <<EOF
namespace ${PROJECT_NAME}.Common.Constants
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
EOF

create_file "Common/Responses/ApiResponse.cs" <<EOF
namespace ${PROJECT_NAME}.Common.Responses
{
    public class ApiResponse<T>
    {
        public bool Success { get; set; }
        public string Message { get; set; }
        public T? Data { get; set; }
    }
}
EOF

create_file "Common/Responses/ApiResponseFactory.cs" <<EOF
namespace ${PROJECT_NAME}.Common.Responses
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
EOF

create_file "Data/AppDbContext.cs" <<EOF
using Microsoft.EntityFrameworkCore;

namespace ${PROJECT_NAME}.Data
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
EOF

create_file "Exceptions/BadRequestException.cs" <<EOF
namespace ${PROJECT_NAME}.Exceptions
{
    public class BadRequestException : Exception
    {
        public BadRequestException(string message) : base(message)
        {
        }
    }
}
EOF

create_file "Exceptions/ConflictException.cs" <<EOF
namespace ${PROJECT_NAME}.Exceptions
{
    public class ConflictException : Exception
    {
        public ConflictException(string message) : base(message)
        {
        }
    }
}
EOF

create_file "Exceptions/NotFoundException.cs" <<EOF
namespace ${PROJECT_NAME}.Exceptions
{
    public class NotFoundException : Exception
    {
        public NotFoundException(string message) : base(message)
        {
        }
    }
}
EOF

create_file "Helper/Interfaces/IJwtHelper.cs" <<EOF
using ${PROJECT_NAME}.Models.DTOs.UserDto;

namespace ${PROJECT_NAME}.Helper.Interfaces
{
    public interface IJwtHelper
    {
        string GenerateAccessJwtToken(UserResponseDto user, TimeSpan expiry);
        string GenerateRefreshJwtToken(UserResponseDto user, TimeSpan expiry);
        Guid ValidateRefreshToken(string refreshToken);
    }
}
EOF

create_file "Helper/Implementations/JwtHelper.cs" <<EOF
using ${PROJECT_NAME}.Common.Constants;
using ${PROJECT_NAME}.Helper.Interfaces;
using ${PROJECT_NAME}.Models.DTOs.UserDto;
using Microsoft.IdentityModel.Tokens;
using System.IdentityModel.Tokens.Jwt;
using System.Security.Claims;
using System.Text;

namespace ${PROJECT_NAME}.Helper.Implementations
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

            Console.WriteLine(\$"Sub Claim = {userId}");

            if (!Guid.TryParse(userId, out var parsedUserId))
            {
                throw new SecurityTokenException(ResponseMessages.InvalidUserId);
            }

            return parsedUserId;
        }
    }
}
EOF

create_file "Helper/Interfaces/IPasswordHasher.cs" <<EOF
namespace ${PROJECT_NAME}.Helper.Interfaces
{
    public interface IPasswordHasher
    {
        string HashPassword(string password);
        bool VerifyPassword(string password, string hashedPassword);
    }
}
EOF

create_file "Helper/Implementations/PasswordHasher.cs" <<EOF
using ${PROJECT_NAME}.Helper.Interfaces;

namespace ${PROJECT_NAME}.Helper.Implementations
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
EOF

create_file "Middlewares/ExceptionMiddleware.cs" <<EOF
using ${PROJECT_NAME}.Exceptions;
using Microsoft.EntityFrameworkCore;

namespace ${PROJECT_NAME}.Middlewares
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
EOF

create_file "Models/DTOs/UserDto/UserResponseDto.cs" <<EOF
namespace ${PROJECT_NAME}.Models.DTOs.UserDto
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
EOF

create_file "Models/DTOs/UserDto/CreateUserDto.cs" <<EOF
namespace ${PROJECT_NAME}.Models.DTOs.UserDto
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
EOF

create_file "Models/DTOs/UserDto/UpdateUserDto.cs" <<EOF
namespace ${PROJECT_NAME}.Models.DTOs.UserDto
{
    public class UpdateUserDto
    {
        public string? Name { get; set; }
        public string? Email { get; set; }
        public string? Role { get; set; }
        public string? PhoneNumber { get; set; }
    }
}
EOF

create_file "Dockerfile" <<EOF
FROM mcr.microsoft.com/dotnet/sdk:10.0 AS build
WORKDIR /src
COPY ["${PROJECT_NAME}.csproj", "./"]
RUN dotnet restore "${PROJECT_NAME}.csproj"
COPY . .
RUN dotnet publish "${PROJECT_NAME}.csproj" -c Release -o /app/publish

FROM mcr.microsoft.com/dotnet/aspnet:10.0 AS final
WORKDIR /app
COPY --from=build /app/publish .
ENTRYPOINT ["dotnet", "${PROJECT_NAME}.dll"]
EOF

create_file ".gitignore" <<EOF
bin/
obj/
.vs/
.vscode/
.env
*.user
*.suo
*.log
EOF

create_file ".env" <<EOF
ConnectionStrings__DefaultConnection=Host=localhost;Port=5432;Database=app_db;Username=postgres;Password=postgres
Jwt__Key=your-super-secret-jwt-key-change-this-in-production
Jwt__Issuer=${PROJECT_NAME}
Jwt__Audience=${PROJECT_NAME}
EOF

echo ""
echo "Scaffolding complete for '$PROJECT_NAME'."

# 4. Install required NuGet packages
if [[ -n "$CSPROJ_FILE" ]]; then
    echo ""
    echo "Installing required NuGet packages..."
    PACKAGES=(
        "Npgsql.EntityFrameworkCore.PostgreSQL"
        "Microsoft.EntityFrameworkCore.Design"
        "Microsoft.EntityFrameworkCore.Tools"
        "Microsoft.AspNetCore.Authentication.JwtBearer"
        "BCrypt.Net-Next"
        "DotNetEnv"
        "Swashbuckle.AspNetCore"
        "Swashbuckle.AspNetCore.SwaggerUI"
    )
    for pkg in "${PACKAGES[@]}"; do
        dotnet add "$CSPROJ_FILE" package "$pkg"
    done
else
    echo ""
    echo "[SKIPPED PACKAGES] No *.csproj file found in $ROOT."
fi

# 5. Configure Swagger in Program.cs instead of OpenAPI
PROGRAM_CS="$ROOT/Program.cs"
if [[ -f "$PROGRAM_CS" ]]; then
    if grep -q "AddSwaggerGen" "$PROGRAM_CS"; then
        echo "[SKIPPED Program.cs] Swagger already configured."
    else
        sed -i 's/builder\.Services\.AddOpenApi();/builder.Services.AddEndpointsApiExplorer();\nbuilder.Services.AddSwaggerGen();/g' "$PROGRAM_CS"
        sed -i 's/app\.MapOpenApi();/app.UseSwagger();\napp.UseSwaggerUI();/g' "$PROGRAM_CS"
        echo "[UPDATED Program.cs] Configured Swagger instead of OpenAPI."
    fi
else
    echo "[SKIPPED Program.cs] Program.cs not found."
fi

# 6. Include folders in *.csproj so empty folders appear as solid folders in Visual Studio
if [[ -n "$CSPROJ_FILE" ]]; then
    FOLDERS_TO_ADD=()
    for dir in "${DIRECTORIES[@]}"; do
        win_dir="${dir//\//\\}"
        if ! grep -qiE "Include=\"${win_dir//\\/\\\\}\\\?\"" "$CSPROJ_FILE" && ! grep -qiE "Include=\"${dir}/?\"" "$CSPROJ_FILE"; then
            FOLDERS_TO_ADD+=("${win_dir}\\")
        fi
    done

    if [[ ${#FOLDERS_TO_ADD[@]} -gt 0 ]]; then
        if command -v python3 >/dev/null 2>&1; then
            python3 - "$CSPROJ_FILE" "${FOLDERS_TO_ADD[@]}" <<'PYEOF'
import sys
import xml.etree.ElementTree as ET

csproj_path = sys.argv[1]
folders = sys.argv[2:]

tree = ET.parse(csproj_path)
root = tree.getroot()

folder_group = None
for ig in root.findall("ItemGroup"):
    if ig.find("Folder") is not None:
        folder_group = ig
        break

if folder_group is None:
    folder_group = ET.SubElement(root, "ItemGroup")

for f in folders:
    el = ET.SubElement(folder_group, "Folder")
    el.set("Include", f)

ET.indent(tree, space="  ")
tree.write(csproj_path, encoding="utf-8", xml_declaration=False)
PYEOF
        else
            # Fallback: insert ItemGroup before </Project>
            ITEM_GROUP="  <ItemGroup>\n"
            for f in "${FOLDERS_TO_ADD[@]}"; do
                ITEM_GROUP+="    <Folder Include=\"$f\" />\n"
            done
            ITEM_GROUP+="  </ItemGroup>\n"
            sed -i "s|</Project>|${ITEM_GROUP}</Project>|" "$CSPROJ_FILE"
        fi
        echo "[UPDATED csproj ] Added ${#FOLDERS_TO_ADD[@]} folder(s) to $(basename "$CSPROJ_FILE")."
    else
        echo "[SKIPPED csproj ] All folders already included in $(basename "$CSPROJ_FILE")."
    fi
fi
