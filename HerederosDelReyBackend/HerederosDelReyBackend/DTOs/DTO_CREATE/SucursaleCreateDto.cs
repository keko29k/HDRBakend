namespace HerederosDelReyBackend.DTOs.DTO_CREATE
{
    public class SucursaleCreateDto
    {
        public string Nombre { get; set; } = null!;

        public string? Direccion { get; set; }

        [System.ComponentModel.DataAnnotations.RegularExpression(@"^[67]\d{7}$", ErrorMessage = "El celular debe tener 8 dígitos y empezar con 6 o 7.")]
        public string? Telefono { get; set; }

        public string? Correo { get; set; }
    }
}
