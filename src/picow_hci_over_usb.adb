with RP.Device;

with CYW43;
with Interfaces.C;
with USB.Device.Serial;
with USB.Device;
with USB;
with HAL; use HAL;
with Logger;
with RP.Flash;
with Util;
with Bluetooth;

procedure Picow_HCI_Over_USB is
   Fatal_Error     : exception;
   Max_Packet_Size : constant := 64;

   use type Interfaces.C.int;
   use type USB.Device.Init_Result;
   Status : USB.Device.Init_Result;

   Message : String (1 .. Max_Packet_Size);
   Length  : HAL.UInt32;

   HCI_Init_Result   : Interfaces.C.int;
   CYW_Driver_Started : Boolean := False;

begin

   Util.Init_USB_Stack;
   Logger.Set_Printer (Util.Print'Access);

   CYW43.Init;
   while not Util.USB_Access.Is_Connected loop
      delay 0.001;
   end loop;
   Util.USB_Status.Set_Connected (True);

   loop
      Bluetooth.USB_To_HCI;
      
      if Util.USB_Access.Is_Serial_Connected then
         Util.USB_Access.Read_Serial (Message, Length);
         if Length = 0 then
            null;
         elsif Message (1 .. Positive (Length)) = "start" then
            null;
         elsif Message (1 .. Positive (Length)) = "uid" then
            Logger.Log ("UID:" & RP.Flash.Unique_Id'Image);
         elsif Message (1 .. Positive (Length)) = "status" then
            Bluetooth.Status;
         elsif Message (1 .. Positive (Length)) = "led0" then
            CYW43.Set_GPIO (0, 1);
         elsif Message (1 .. Positive (Length)) = "led0_off" then
            CYW43.Set_GPIO (0, 0);
         elsif Message (1 .. Positive (Length)) = "test_cpu2" then
            Bluetooth.Test_CPU2_Flag := True;
         else
            Logger.Log
              ("Unknown Command: " & Message (1 .. Positive (Length)));
         end if;
      end if;

      delay 0.001;
   end loop;
end Picow_HCI_Over_USB;
