namespace HerederosDelReyBackend.DTOs.DTO_CREATE
{
    public class ClienteCreateDto
    {
        public string Nombres { get; set; } = null!;

        public string? Apellidos { get; set; }

        public string? NitCi { get; set; }

        [System.ComponentModel.DataAnnotations.RegularExpression(@"^[67]\d{7}$", ErrorMessage = "El celular debe tener 8 dígitos y empezar con 6 o 7.")]
        public string? Telefono { get; set; }

        public string? Correo { get; set; }

        public string? Direccion { get; set; }

        public DateOnly? FechaNacimiento { get; set; }

        public string? Observacion { get; set; }
    }
}
