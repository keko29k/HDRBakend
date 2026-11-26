using System.Security.Claims;

namespace HerederosDelReyBackend.Security
{
    /// <summary>
    /// Decide de qué sucursal puede ver datos el usuario del token.
    ///  - Administrador: la sucursal que pida (null = todas).
    ///  - Cualquier otro rol (vendedor): siempre la sucursal de su token,
    ///    sin importar lo que mande el cliente.
    /// </summary>
    public static class SucursalClaims
    {
        public static bool EsAdministrador(this ClaimsPrincipal user)
        {
            var rol = (user.FindFirstValue(ClaimTypes.Role) ?? string.Empty).Trim().ToUpperInvariant();
            return rol == "ADMINISTRADOR" || rol == "ADMIN";
        }

        public static int? IdSucursalToken(this ClaimsPrincipal user)
        {
            return int.TryParse(user.FindFirst("IdSucursal")?.Value, out var id) && id > 0
                ? id
                : null;
        }

        /// <summary>
        /// Sucursal con la que se debe filtrar. Para un vendedor sin sucursal
        /// en el token devuelve 0, que no coincide con ningún registro.
        /// </summary>
        public static int? SucursalVisible(this ClaimsPrincipal user, int? solicitada)
        {
            if (user.EsAdministrador())
                return solicitada is > 0 ? solicitada : null;

            return user.IdSucursalToken() ?? 0;
        }
    }
}
