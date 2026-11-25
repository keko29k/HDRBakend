namespace HerederosDelReyBackend.Exceptions
{
    /// <summary>
    /// Dato que no tiene sentido (fecha de nacimiento futura, precio de venta
    /// menor al de compra, etc.). Se responde con 400 Bad Request { mensaje }.
    /// </summary>
    public class ValidacionException : Exception
    {
        public ValidacionException(string mensaje) : base(mensaje)
        {
        }
    }
}
