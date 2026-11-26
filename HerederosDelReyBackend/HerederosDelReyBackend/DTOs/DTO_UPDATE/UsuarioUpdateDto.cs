using System.ComponentModel.DataAnnotations;

namespace HerederosDelReyBackend.DTOs
{
    public class UsuarioUpdateDto
    {
        public int IdSucursal { get; set; }

        public string Nombres { get; set; } = null!;

        public string? Apellidos { get; set; }

        public string? Rol { get; set; }

        public string Usuario1 { get; set; } = null!;

        public string PasswordHash { get; set; } = null!;

        [System.ComponentModel.DataAnnotations.RegularExpression(@"^[67]\d{7}$", ErrorMessage = "El celular debe tener 8 dígitos y empezar con 6 o 7.")]
        public string? Telefono { get; set; }

        public string? Correo { get; set; }

        public string? Foto { get; set; }
    }
}
